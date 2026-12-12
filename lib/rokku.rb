# frozen_string_literal: true

require "rokku/version"
require "rokku/errors"
require "rokku/roles"
require "rokku/rest_actions"
require "rokku/target"
require "rokku/policy_lookup"
require "rokku/check"
require "rokku/legacy_check"

module Rokku
  PRODUCTION = "production"

  # Hanami sets HANAMI_ENV; plain Rack apps set RACK_ENV.
  def self.env
    ENV.fetch("HANAMI_ENV") { ENV.fetch("RACK_ENV", "development") }
  end

  # Warnings point at policy mistakes during development; in production they
  # would only add log noise, and the request is denied either way.
  def self.warn(message)
    return if env == PRODUCTION

    Kernel.warn("[rokku] #{message}")
  end
end

module Hanami
  # Mixin for actions. Kept under Hanami:: so existing `include Hanami::Rokku`
  # lines keep working; everything else lives in the top-level Rokku module.
  # No included hook: including it adds these two methods and nothing else.
  module Rokku
    private

    # Role check: may this user run this action at all?
    #
    # Standard pattern — the policy and method come from the action's class name,
    # so one `before :check_authorization` in the base action covers every route:
    #   authorized?(current_user)
    #   Fsm::Actions::WorkOrders::Update -> Fsm::Policies::WorkOrdersPolicy#update?
    #   (naming rule in Rokku::PolicyLookup; errors print the class name expected)
    #
    # Custom (non-REST) actions name their policy method:
    #   authorized?(current_user, permission: :archive?)
    #
    # Escape hatch, for a class that doesn't follow <App>::Actions::<Resource>::<Action>
    # or a check against another policy — nothing is taken from the class name:
    #   authorized?(current_user, policy: Fsm::Policies::WorkOrdersPolicy, action: :update)
    #
    # action: is one of new create show index edit update destroy (see
    # Rokku::RestActions). Rokku 2 manual mode (namespace:, resource:, action:
    # as strings) still works.
    #
    # Returns false for a signed-out user (nil). Raises Rokku::PolicyNotFound
    # when no policy class exists, because that is a setup error, not a denial.
    #
    # YOUR TURN (fix 1) — step 5 of 6. Tests: test/rokku/authorized_test.rb
    # (all of it should pass once this is done) and authorize_bang_test.rb.
    #
    # Rokku 2 called user.roles straight away, so a signed-out user (nil)
    # crashed with a 500. Deny nil first. Then: build the check with
    # rokku_check (below), read the roles with ::Rokku::Roles.for, and let
    # ::Rokku::LegacyCheck.call decide.
    #
    # Inside Hanami::Rokku, a bare Rokku means Hanami::Rokku. Write
    # ::Rokku::Roles (leading ::) to reach the top-level module.
    #
    # Direction: one guard clause, then three lines.
    def authorized?(user, policy: nil, action: nil, permission: nil, namespace: nil, resource: nil)
      raise NotImplementedError, "YOUR TURN (fix 1): Hanami::Rokku#authorized?"
    end

    # Same check, but raises instead of returning false, so the base action
    # can map the errors once in handle_exception:
    # NotSignedIn -> redirect to sign-in, NotAuthorized -> 403.
    #
    # YOUR TURN (fix 1), same step. Test: test/rokku/authorize_bang_test.rb
    #
    # Same as authorized?, with two differences: nil raises
    # ::Rokku::NotSignedIn (so the app can redirect to sign-in), and a denial
    # raises ::Rokku::NotAuthorized with the check, so its message names the
    # policy method. Allowed returns true.
    #
    # Direction: don't call authorized? here; you need the check object for
    # the error, so build it the same way.
    def authorize!(user, policy: nil, action: nil, permission: nil, namespace: nil, resource: nil)
      raise NotImplementedError, "YOUR TURN (fix 1): Hanami::Rokku#authorize!"
    end

    # Prefixed so it cannot clash with an app's own private methods.
    def rokku_check(policy:, action:, permission:, namespace:, resource:)
      ::Rokku::Check.build(
        action_class_name: self.class.name,
        policy: policy,
        action: action,
        permission: permission,
        namespace: namespace,
        resource: resource
      )
    end
  end
end
