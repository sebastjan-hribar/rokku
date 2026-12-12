# frozen_string_literal: true

module Rokku
  # Calls a Rokku 2 style policy: Policy.new(roles).<permission>
  #
  # Phase 2 adds Rokku::Policy (the allow DSL); whether this format stays in
  # Rokku 3 as an adapter is decided there.
  module LegacyCheck
    # Every way this can go wrong ends in a denial with a warning, never in a
    # 500: an authorization check must fail closed. The one exception is an
    # error that isn't about authorization at all (see the rescue).
    def self.call(check:, roles:)
      # A custom action (Archive) has no entry in RestActions::PERMISSIONS,
      # and Rokku never guesses a method name from the class name, so the
      # action has to name its policy method itself.
      if check.permission.nil?
        Rokku.warn "#{check.action_class_name} is not a REST action (new create show index edit update destroy); pass permission: :<method>? to authorized?/authorize!. Denying."
        return false
      end

      policy = check.policy_class.new(roles)

      # A missing method is a gap in the policy, not a reason to crash the
      # request; the warning tells the developer what to add.
      unless policy.respond_to?(check.permission)
        Rokku.warn "#{policy.class} has no #{check.permission} method."
        return false
      end

      # check.permission is a symbol from RestActions::PERMISSIONS or from the
      # action's own permission: argument, never a name built here, so
      # public_send only ever calls a method someone wrote down.
      allowed = policy.public_send(check.permission)
      # Policies may return any truthy value; callers get exactly true or false.
      allowed ? true : false
    rescue NoMethodError => e
      # Generated Rokku 2 policies compute (@authorized_roles_for_x & @user_roles).any?
      # With the role list still commented out, nil & roles is false and
      # false.any? raises. An unset list means nobody is allowed: deny.
      # Any other NoMethodError is a real bug in a policy, so it is re-raised
      # unchanged, with its original message and line.
      if commented_out_role_list?(e)
        Rokku.warn "#{check}: the role list is not set"
        false
      else
        raise
      end
    end

    # Compares the error's data, not its message: message texts change
    # between Ruby versions (3.4 changed how method names are quoted).
    def self.commented_out_role_list?(error)
      error.receiver == false && error.name == :any?
    end
  end
end
