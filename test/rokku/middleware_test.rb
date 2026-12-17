# frozen_string_literal: true

require "test_helper"

# Rokku::Middleware with a plain Ruby stand-in for the mounted app and the
# session. No Rack gem needed: a Rack app is anything with call(env).
describe Rokku::Middleware do
  let(:inner_app) { ->(_env) { [200, {"content-type" => "text/plain"}, ["dashboard"]] } }
  let(:users) do
    {
      1 => RolesUser.new(id: 1, roles: ["super_admin"]),
      2 => RolesUser.new(id: 2, roles: ["translator"])
    }
  end
  let(:load_user) { ->(user_id) { users[user_id] } }
  let(:middleware) { Rokku::Middleware.new(inner_app, roles: %w[super_admin], load_user: load_user) }

  def env_with(session)
    {"rack.session" => session}
  end

  it "lets a user with one of the roles through" do
    status, _headers, body = middleware.call(env_with(current_user: 1))

    _(status).must_equal 200
    _(body).must_equal ["dashboard"]
  end

  it "returns 403 for a signed-in user without the role" do
    status, _headers, _body = middleware.call(env_with(current_user: 2))

    _(status).must_equal 403
  end

  it "redirects to the login path without a user in the session" do
    status, headers, _body = middleware.call(env_with({}))

    _(status).must_equal 302
    _(headers["location"]).must_equal "/login"
  end

  it "redirects when there is no session at all" do
    _(middleware.call({}).first).must_equal 302
  end

  it "redirects when the user no longer exists" do
    _(middleware.call(env_with(current_user: 99)).first).must_equal 302
  end

  it "accepts its options as one hash, the way Sidekiq::Web.use passes them on" do
    options = {roles: %w[super_admin], load_user: load_user}

    _(Rokku::Middleware.new(inner_app, options).call(env_with(current_user: 1)).first).must_equal 200
  end

  it "lets an error while loading the user through instead of hiding it" do
    broken = Rokku::Middleware.new(inner_app, roles: %w[super_admin], load_user: ->(_id) { raise IOError, "database down" })

    _ { broken.call(env_with(current_user: 1)) }.must_raise IOError
  end

  describe "options" do
    it "raises without roles" do
      _ { Rokku::Middleware.new(inner_app, load_user: load_user) }.must_raise Rokku::Error
      _ { Rokku::Middleware.new(inner_app, roles: "super_admin", load_user: load_user) }.must_raise Rokku::Error
    end

    it "has no session_key: or login_path: options (fixed: :current_user, /login)" do
      _ { Rokku::Middleware.new(inner_app, roles: %w[super_admin], load_user: load_user, login_path: "/sign-in") }.must_raise Rokku::Error
    end

    it "raises without load_user" do
      error = _ { Rokku::Middleware.new(inner_app, roles: %w[super_admin]) }.must_raise Rokku::Error

      _(error.message).must_include "needs load_user:"
    end

    it "raises for an unknown option, such as Rokku 2's required_role:" do
      error = _ { Rokku::Middleware.new(inner_app, required_role: "super_admin", roles: %w[super_admin], load_user: load_user) }.must_raise Rokku::Error

      _(error.message).must_include "required_role"
    end
  end
end
