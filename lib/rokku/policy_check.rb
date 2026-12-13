# frozen_string_literal: true
 
module Rokku
  # Runs one check against its policy and returns true or false.
  # A class that isn't a Rokku::Policy (e.g. a Rokku 2 policy with role
  # lists) raises: Rokku 3 reads only allow lines.
  #
  # Called by authorized?/authorize! in lib/rokku.rb with the Check built
  # from the action's class name (lib/rokku/check.rb) and the user's roles
  # (lib/rokku/roles.rb). Replaces phase 1's LegacyCheck.
  module PolicyCheck
    def self.call(check:, roles:)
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
 
      # Why: the format is right, so the policy's own allow lines decide.
      # allows? also raises if the policy has no line for this action.
      policy_class.allows?(action: check.action, roles: roles)
    end
  end
end
 