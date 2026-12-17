# frozen_string_literal: true

module Rokku
  # Runs a check against its policy. A class that isn't a Rokku::Policy
  # (e.g. a Rokku 2 policy with role lists) raises: Rokku 3 reads only allow
  # lines.
  #
  # Called from lib/rokku.rb with the Check built from the action's class
  # name (lib/rokku/check.rb), the user and the user's roles (lib/rokku/roles.rb):
  #   call             the role check          authorized?(user), authorize!(user)
  #   call_for_record  the record check        authorized?(user, record), authorize!(user, record)
  #   index_filter     the list filter lambda  index_scope(user)
  #   params_problem   the field check         permitted_params(user, params)
  #   field_permissions what a form may show   field_permissions(user)
  module PolicyCheck
    def self.call(check:, roles:)
      policy_class = rokku_policy!(check)

      # Why: the format is right, so the policy's own allow lines decide.
      # allows? also raises if the policy has no line for this action.
      policy_class.allows?(action: check.action, roles: roles)
    end

    def self.call_for_record(check:, user:, roles:, record:)
      policy_class = rokku_policy!(check)
      policy_class.allows_record?(action: check.action, user: user, roles: roles, record: record)
    end

    # Why always the index lines, not check.action: a list is what index
    # shows, whichever action asks for it.
    def self.index_filter(check:, user:, roles:)
      policy_class = rokku_policy!(check)
      policy_class.index_filter(user: user, roles: roles)
    end

    # Submitted params against the permit lines of this action (create,
    # update). nil when all is allowed, otherwise what was refused.
    def self.params_problem(check:, roles:, params:)
      policy_class = rokku_policy!(check)
      policy_class.params_problem(action: check.action, roles: roles, params: params)
    end

    # The form shown by new is submitted to create, edit's to update, so
    # their field permissions are those of the action they submit to.
    FORM_ACTIONS = {new: :create, edit: :update}.freeze

    def self.field_permissions(check:, roles:)
      policy_class = rokku_policy!(check)
      action = FORM_ACTIONS.fetch(check.action, check.action)
      policy_class.field_permissions(action: action, roles: roles)
    end

    # The policy class from the check, if it is a Rokku 3 policy. One guard
    # for all three entry points, so none of them can forget it.
    def self.rokku_policy!(check)
      # Why: check is the Check object, not the policy. policy_class is
      # whatever PolicyLookup found under the expected name.
      policy_class = check.policy_class

      # Why raise: a Rokku 2 policy (role lists, ?-methods) or a module found
      # under the policy's name is a setup mistake, not a denial. Denying
      # would lock everyone out with no hint why.
      # Why is_a?(Class) first: < only works on classes, and && stops at the
      # first false, so < is never called on a module.
      unless policy_class.is_a?(Class) && policy_class < Rokku::Policy
        raise Rokku::Error, "#{policy_class} is not a Rokku 3 policy. Make it inherit from Rokku::Policy and use allow lines, e.g. allow :index, roles: %w[admin]."
      end

      policy_class
    end
    private_class_method :rokku_policy!
  end
end
