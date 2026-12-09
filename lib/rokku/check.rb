# frozen_string_literal: true

module Rokku
  # What one authorization call checks: which policy class, which method.
  # permission is nil when the action is not one of the REST actions and no
  # permission: was passed; the check then denies.
  Check = Data.define(:policy_class, :permission, :action_class_name)

  class Check
    # Takes from the action's class name whatever the caller did not pass.
    # Usually that is everything; policy:, action: and permission: override parts.
    def self.build(action_class_name:, policy:, action:, permission:, namespace:, resource:)
      if !policy.nil? && !policy.is_a?(Class)
        raise ArgumentError, "policy: must be a policy class, got #{policy.inspect}"
      end

      # Parse the class name only when something is missing, so the policy:
      # escape hatch also works outside <Ns>::Actions::<Resource>::<Action>.
      needs_policy_lookup = policy.nil? && (namespace.nil? || resource.nil?)
      needs_action_name = permission.nil? && action.nil?
      parsed = nil
      if needs_policy_lookup || needs_action_name
        parsed = Target.from_class_name(action_class_name)
      end

      policy_class = policy
      if policy_class.nil?
        policy_class = look_up_policy(namespace: namespace, resource: resource, parsed: parsed, action_class_name: action_class_name)
      end

      if permission.nil?
        action_name = action || parsed.action
        permission = RestActions.permission_for(action_name)
      end

      new(policy_class: policy_class, permission: permission, action_class_name: action_class_name)
    end

    def self.look_up_policy(namespace:, resource:, parsed:, action_class_name:)
      PolicyLookup.find!(
        namespace: (namespace || parsed.namespace).to_s,
        resource: resource.nil? ? parsed.resource : resource.to_s.split("::"),
        action_class_name: action_class_name
      )
    end

    def to_s
      "#{policy_class}##{permission || "(no permission)"}"
    end
  end
end
