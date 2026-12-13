# frozen_string_literal: true

module Rokku
  # What one authorization call checks: which policy class, which method.
  # Everything comes from the action's class name; there are no options.
  #   Fsm::Actions::WorkOrders::Update -> Fsm::Policies::WorkOrdersPolicy, :update?
  Check = Data.define(:policy_class, :permission, :action_class_name)

  class Check
    def self.build(action_class_name:)
      target = Target.from_class_name(action_class_name)
      policy_class = PolicyLookup.find!(
        namespace: target.namespace,
        resource: target.resource,
        action_class_name: action_class_name
      )
      permission = PolicyMethod.for(target.action)

      new(policy_class: policy_class, permission: permission, action_class_name: action_class_name)
    end

    def to_s
      "#{policy_class}##{permission}"
    end
  end
end
