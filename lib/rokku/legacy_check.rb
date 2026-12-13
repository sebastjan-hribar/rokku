# frozen_string_literal: true

module Rokku
  # Calls a role-list policy: Policy.new(roles).<permission>
  #
  # Phase 2 adds Rokku::Policy (the allow DSL); whether this format stays in
  # Rokku 3 is decided there.
  module LegacyCheck
    # A request that doesn't match a role is denied (false). A policy that
    # breaks the convention raises, with a message that says what to fix: that
    # is a developer mistake, and the test suite should show it, not users.
    def self.call(check:, roles:)
      policy = check.policy_class.new(roles)

      unless policy.respond_to?(check.permission)
        raise Error, "#{check.policy_class} must define #{check.permission} (for #{check.action_class_name})."
      end

      # check.permission comes from the action's own class name (PolicyMethod),
      # and the guard above made sure the policy defines it.
      allowed = policy.public_send(check.permission)
      # Policies may return any truthy value; callers get exactly true or false.
      allowed ? true : false
    rescue NoMethodError => e
      # Any other NoMethodError is a real bug in a policy: re-raise it unchanged.
      raise unless commented_out_role_list?(e)

      # A role list left commented out: (nil & roles) is false, false.any? raises.
      raise Error, "#{check}: the role list is not set. Give every action a list; an empty [] denies everyone."
    end

    # Compares the error's data, not its message: message texts change
    # between Ruby versions (3.4 changed how method names are quoted).
    def self.commented_out_role_list?(error)
      error.receiver == false && error.name == :any?
    end
  end
end
