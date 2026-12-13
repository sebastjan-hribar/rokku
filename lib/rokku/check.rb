# frozen_string_literal: true

module Rokku
  # What one authorization call checks: which policy class, which action.
  # Everything comes from the action's class name; there are no options.
  #   Fsm::Actions::WorkOrders::Update -> Fsm::Policies::WorkOrdersPolicy, :update
  Check = Data.define(:policy_class, :action, :action_class_name)

  class Check
    def self.build(action_class_name:)
      target = Target.from_class_name(action_class_name)
      policy_class = PolicyLookup.find!(
        namespace: target.namespace,
        resource: target.resource,
        action_class_name: action_class_name
      )
      action = ActionName.for(target.action)

      new(policy_class: policy_class, action: action, action_class_name: action_class_name)
    end

    # How a check reads in messages and logs: names the allow line to look at.
    #   "Fsm::Policies::WorkOrdersPolicy (allow :update)"
    def to_s
      "#{policy_class} (allow :#{action})"
    end
  end
end
