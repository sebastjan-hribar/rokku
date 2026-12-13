# frozen_string_literal: true

require "rokku/version"
require "rokku/errors"
require "rokku/roles"
require "rokku/target"
require "rokku/policy_lookup"
require "rokku/policy_method"
require "rokku/check"
require "rokku/legacy_check"

module Hanami
  # Mixin for actions. Kept under Hanami:: so existing `include Hanami::Rokku`
  # lines keep working; everything else lives in the top-level Rokku module.
  # No included hook: including it adds these methods and nothing else.
  #
  # Convention over configuration: there are no options. Everything comes
  # from the action's class name:
  #   Fsm::Actions::WorkOrders::Update -> Fsm::Policies::WorkOrdersPolicy#update?
  #   Fsm::Actions::Admin::Users::Index -> Fsm::Policies::Admin::UsersPolicy#index?
  #   Fsm::Actions::WorkOrders::MarkDone -> Fsm::Policies::WorkOrdersPolicy#mark_done?
  # Anything that doesn't follow the convention raises a Rokku::Error saying
  # what to change. Only facts about the request (signed out, wrong role) deny.
  module Rokku
    private

    # Role check: may this user run this action at all?
    # A signed-out user (nil) gets false.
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
    def authorized?(user)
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
    def authorize!(user)
      raise NotImplementedError, "YOUR TURN (fix 1): Hanami::Rokku#authorize!"
    end

    # Prefixed so it cannot clash with an app's own private methods.
    def rokku_check
      ::Rokku::Check.build(action_class_name: self.class.name)
    end
  end
end
