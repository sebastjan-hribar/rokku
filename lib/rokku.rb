# frozen_string_literal: true

require "rokku/version"
require "rokku/errors"
require "rokku/validate"
require "rokku/roles"
require "rokku/target"
require "rokku/policy_lookup"
require "rokku/action_name"
require "rokku/check"
require "rokku/conditions"
require "rokku/rule_types"
require "rokku/rule"
require "rokku/field_rules"
require "rokku/policy"
require "rokku/policy_check"
require "rokku/middleware"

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
    # Stands for "no record given", so authorize!(user) and
    # authorize!(user, record: nil) can be told apart. nil means the repo found
    # nothing, and that must not quietly fall back to the role check.
    NO_RECORD = Object.new.freeze
    private_constant :NO_RECORD

    private

    # May this user run this action (and, with a record, on this record)?
    # Returns true or false. Use it when the action should do something
    # else on "no" (redirect, show a message); otherwise use authorize!.
    #   authorized?(user)                     the role check: any allow line for the role
    #   authorized?(user, record: work_order) the record check: the line's if: must hold
    # record: is a keyword (house convention), so Rokku 2's options
    # (action:, resource:) fail with Ruby's own "unknown keyword" error.
    def authorized?(user, record: NO_RECORD)
      # Why: Rokku 2 called user.roles straight away, so a signed-out user
      # crashed the request with a 500. Being signed out is a fact about the
      # request, not a bug, so it denies.
      return false if user.nil?

      # Why: the policy class and action name come from this action's class
      # name (convention over configuration), so the action passes no options.
      check = rokku_check
      rokku_allowed?(check: check, user: user, record: record)
    end

    # Same check, but raises instead of returning false, so the base action
    # maps the errors once in handle_exception:
    # NotSignedIn -> redirect to sign-in, NotAuthorized -> 403.
    # The default choice: a forgotten "no" branch still stops the request.
    #   authorize!(user)                     in the base action's before hook
    #   authorize!(user, record: work_order) in handle, once the record is loaded
    def authorize!(user, record: NO_RECORD)
      # Why: a separate error from NotAuthorized, so the app can send a
      # signed-out user to sign in instead of showing a 403.
      raise ::Rokku::NotSignedIn if user.nil?

      # Why: built here, not via authorized?, because the error needs the
      # check to name the allow line in its message.
      check = rokku_check

      return true if rokku_allowed?(check: check, user: user, record: record)

      # Why: the message reads "Not authorized: <Policy> (allow :<action>)",
      # so a log line says exactly which rule denied.
      raise ::Rokku::NotAuthorized, check
    end

    # The list filter from the policy's index lines, for the repo:
    #   users = user_repo.all_by_name(scope: index_scope(current_user))
    # The repo calls it with its relation: scope.call(users).
    def index_scope(user)
      # Why raise: a list is never shown to a signed-out user; the before
      # hook should have stopped the request already.
      raise ::Rokku::NotSignedIn if user.nil?

      roles = ::Rokku::Roles.for(user)
      ::Rokku::PolicyCheck.index_filter(check: rokku_check, user: user, roles: roles)
    end

    # The submitted params, checked against the policy's permit lines for
    # this action (Create -> :create, Update -> :update):
    #   attributes = permitted_params(current_user, params: request.params[:user])
    #   user_repo.update(user.id, attributes)
    # Returns them unchanged when all is allowed. A field or value the role may not set
    # raises NotAuthorized (403): the form never offers it, so its presence
    # means a crafted request. Hanami's params block still declares and
    # validates the params; Rokku only decides who may set what.
    def permitted_params(user, params:)
      raise ::Rokku::NotSignedIn if user.nil?

      # Why: a missing form (params[:user] is nil) or a string is a bug in
      # the action, not a permission question.
      unless params.is_a?(Hash)
        raise ::Rokku::Error, "permitted_params takes the form's params hash, e.g. params: request.params[:user]. Got #{params.inspect}."
      end

      # Why symbol keys only: Hanami's validated params always have them.
      # String keys mean raw, unvalidated params (no params block), which the
      # conventions don't allow; one way, no conversion.
      string_keys = params.keys.reject { |key| key.is_a?(Symbol) }
      unless string_keys.empty?
        raise ::Rokku::Error, "permitted_params takes validated params with symbol keys (declare them in the action's params block). Got #{string_keys.inspect}."
      end

      check = rokku_check
      roles = ::Rokku::Roles.for(user)
      problem = ::Rokku::PolicyCheck.params_problem(check: check, roles: roles, params: params)
      raise ::Rokku::NotAuthorized.new(check, detail: problem) if problem

      params
    end

    # What the form may show, for the view (New -> :create, Edit -> :update):
    #   response.render(view, permissions: field_permissions(current_user))
    #   <% if permissions.field?(:company_id) %> … <% end %>
    #   <% if permissions.value?(:roles, value) %> … <% end %>
    def field_permissions(user)
      raise ::Rokku::NotSignedIn if user.nil?

      roles = ::Rokku::Roles.for(user)
      ::Rokku::PolicyCheck.field_permissions(check: rokku_check, roles: roles)
    end

    # The decision authorized? and authorize! share, so the two can't drift.
    def rokku_allowed?(check:, user:, record:)
      # Why: Roles.for raises if user.roles is missing or not an array, so a
      # misconfigured user model fails loudly instead of denying silently.
      roles = ::Rokku::Roles.for(user)

      # Why equal?: true only for the NO_RECORD object itself, never for a
      # record that happens to compare equal to it.
      if record.equal?(NO_RECORD)
        # Why: the leading :: reaches the top-level Rokku module; inside
        # Hanami::Rokku a bare Rokku would mean this module itself.
        return ::Rokku::PolicyCheck.call(check: check, roles: roles)
      end

      # Why: nil means the record wasn't found. That's a 404 the action must
      # handle before asking Rokku, not a question about permissions.
      if record.nil?
        raise ::Rokku::Error, "#{check}: the record is nil. Load it first and return 404 if it's missing."
      end

      ::Rokku::PolicyCheck.call_for_record(check: check, user: user, roles: roles, record: record)
    end

    # Prefixed so it cannot clash with an app's own private methods.
    def rokku_check
      ::Rokku::Check.build(action_class_name: self.class.name)
    end
  end
end
