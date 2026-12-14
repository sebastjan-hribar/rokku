# frozen_string_literal: true

require "rokku/version"
require "rokku/errors"
require "rokku/roles"
require "rokku/target"
require "rokku/policy_lookup"
require "rokku/action_name"
require "rokku/check"
require "rokku/conditions"
require "rokku/rule_types"
require "rokku/rule"
require "rokku/policy"
require "rokku/policy_check"

module Hanami
  # Mixin for actions. Kept under Hanami:: so existing `include Hanami::Rokku`
  # lines keep working; everything else lives in the top-level Rokku module.
  # No included hook: including it adds these methods and nothing else.
  #
  # Convention over configuration: there are no options. Everything comes
  # from the action's class name:
  #   Fsm::Actions::WorkOrders::Update -> Fsm::Policies::WorkOrdersPolicy (allow :update)
  #   Fsm::Actions::Admin::Users::Index -> Fsm::Policies::Admin::UsersPolicy (allow :index)
  #   Fsm::Actions::WorkOrders::MarkDone -> Fsm::Policies::WorkOrdersPolicy (allow :mark_done)
  # Anything that doesn't follow the convention raises a Rokku::Error saying
  # what to change. Only facts about the request (signed out, wrong role) deny.
  module Rokku
    private

    # Role check: may this user run this action at all?
    # Returns true or false. Use it when the action should do something
    # else on "no" (redirect, show a message); otherwise use authorize!.
    def authorized?(user)
      # Why: Rokku 2 called user.roles straight away, so a signed-out user
      # crashed the request with a 500. Being signed out is a fact about the
      # request, not a bug, so it denies.
      return false if user.nil?

      # Why: the policy class and method come from this action's class name
      # (convention over configuration), so the action passes no options.
      check = rokku_check

      # Why: Roles.for raises if user.roles is missing or not an array, so a
      # misconfigured user model fails loudly instead of denying silently.
      roles = ::Rokku::Roles.for(user)

      # Why: the leading :: reaches the top-level Rokku module; inside
      # Hanami::Rokku a bare Rokku would mean this module itself.
      ::Rokku::PolicyCheck.call(check: check, roles: roles)
    end

    # Same check, but raises instead of returning false, so the base action
    # maps the errors once in handle_exception:
    # NotSignedIn -> redirect to sign-in, NotAuthorized -> 403.
    # The default choice: a forgotten "no" branch still stops the request.
    def authorize!(user)
      # Why: a separate error from NotAuthorized, so the app can send a
      # signed-out user to sign in instead of showing a 403.
      raise ::Rokku::NotSignedIn if user.nil?

      # Why: built here instead of calling authorized?, because the error
      # needs the check object to name the policy method in its message.
      check = rokku_check
      roles = ::Rokku::Roles.for(user)

      if ::Rokku::PolicyCheck.call(check: check, roles: roles)
        true
      else
        # Why: the message reads "Not authorized: <Policy>#<method>?", so a
        # log line says exactly which rule denied.
        raise ::Rokku::NotAuthorized, check
      end
    end

    # Prefixed so it cannot clash with an app's own private methods.
    def rokku_check
      ::Rokku::Check.build(action_class_name: self.class.name)
    end
  end
end
