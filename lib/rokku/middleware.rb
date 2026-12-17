# frozen_string_literal: true

module Rokku
  # Role check for a mounted Rack app that has no Hanami actions of its own,
  # e.g. the Sidekiq dashboard:
  #
  #   # config/routes.rb
  #   Sidekiq::Web.use Rokku::Middleware,
  #     roles: %w[super_admin],
  #     load_user: ->(user_id) { Hanami.app["repos.user_repo"].find_by_id(user_id) }
  #   mount Sidekiq::Web, at: "/sidekiq"
  #
  # Reads the user id from session[:current_user] (Tachiban's key), loads the
  # user with load_user:, and lets the request through only if the user has
  # one of the roles. Signed out (or a user that no longer exists): redirect
  # to /login. Wrong role: 403.
  #
  # The session key and the login path are fixed (convention over
  # configuration): every app signs in at /login and keeps the user id there.
  #
  # Why load_user: is a lambda you write: Rokku doesn't know your repos, and
  # the app is the one place that knows how a user is loaded.
  class Middleware
    OPTIONS = %i[roles load_user].freeze
    SESSION_KEY = :current_user
    LOGIN_PATH = "/login"

    # Why validate here: the options are read when the app boots, so a
    # mistake stops the boot instead of failing the first request.
    # Why a plain options hash, not keyword arguments: Sidekiq::Web.use and
    # Rack::Builder#use pass the options on through *args, where they arrive
    # as one hash. A method without keyword parameters takes them either way.
    def initialize(app, options = {})
      unknown_options = options.keys - OPTIONS
      unless unknown_options.empty?
        raise Error, "Rokku::Middleware takes #{OPTIONS.join(", ")}. Got #{unknown_options.inspect}."
      end

      roles = options[:roles]
      Validate.roles!(roles: roles, owner: "Rokku::Middleware")

      load_user = options[:load_user]
      unless load_user.respond_to?(:call)
        raise Error, "Rokku::Middleware needs load_user:, e.g. load_user: ->(user_id) { Hanami.app[\"repos.user_repo\"].find_by_id(user_id) }."
      end

      @app = app
      @roles = roles.dup.freeze
      @load_user = load_user
    end

    def call(env)
      user = current_user(env)

      # Why redirect: being signed out is a fact about the request, as in
      # authorize!'s NotSignedIn.
      return redirect_to_login if user.nil?

      # Why Roles.for: the same rule as everywhere in Rokku, user.roles must
      # be an array; a misconfigured user model raises instead of denying.
      user_roles = Roles.for(user)
      return forbidden unless (@roles & user_roles).any?

      @app.call(env)
    end

    private

    # Why no rescue: if loading the user fails (the database is down), the
    # request fails with that error. Turning it into "signed out" would hide
    # the real problem behind a login page.
    def current_user(env)
      session = env["rack.session"]
      return nil if session.nil?

      user_id = session[SESSION_KEY]
      return nil if user_id.nil?

      @load_user.call(user_id)
    end

    # Why lowercase header names: Rack 3 (Hanami 3) requires them.
    def redirect_to_login
      [302, {"location" => LOGIN_PATH, "content-type" => "text/plain"}, ["Redirecting to #{LOGIN_PATH}"]]
    end

    def forbidden
      [403, {"content-type" => "text/plain"}, ["Forbidden"]]
    end
  end
end
