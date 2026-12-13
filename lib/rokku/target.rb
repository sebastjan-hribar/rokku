# frozen_string_literal: true

module Rokku
  # The parts of an action's class name that Rokku reads the policy from.
  #
  #   Fsm::Actions::WorkOrders::Update     -> Fsm, [WorkOrders], Update
  #   Fsm::Actions::Admin::Users::Index    -> Fsm, [Admin, Users], Index
  #   Admin::Actions::Tasks::New (a slice) -> Admin, [Tasks], New
  #
  # This is the one place that knows Hanami's action naming. If a Hanami
  # version ever names actions differently, this method and its tests change;
  # apps don't.
  #
  # Data.define makes a small read-only value class: Target.new(namespace:,
  # resource:, action:) and target.namespace etc. Nothing else is generated.
  Target = Data.define(:namespace, :resource, :action)

  class Target
    # Segments needed after "Actions": at least one resource and the action.
    MINIMUM_SEGMENTS_AFTER_ACTIONS = 2

    # The class name is split into namespace, resource and action
    # without using the fixed array positions. The anchor is the "Actions" segment
    # so namespace = everything before it, action = the last segment and
    # resource = everything in between.
    #   "Fsm::Actions::WorkOrders::Update"  -> namespace "Fsm", resource ["WorkOrders"], action "Update"
    #   "Fsm::Web::Actions::Admin::Users::Index" -> namespace "Fsm::Web", resource ["Admin", "Users"], action "Index"
    #
    # parsable? decides; if it says no, this method raises TargetNotInferable
    # with the class name and the convention in the message.
    def self.from_class_name(class_name)
      segments = class_name.to_s.split("::")
      actions_idx = segments.find_index("Actions")

      unless parsable?(segments: segments, actions_index: actions_idx)
        raise TargetNotInferable, "Cannot read a policy from #{class_name.inspect}: expected <Namespace>::Actions::<Resource>::<Action>. Rename the class to follow that convention."
      end

      namespace = segments[0...actions_idx].join("::")
      resource = segments[(actions_idx + 1)...-1]
      action = segments.last
      Target.new(namespace: namespace, resource: resource, action: action)
    end

    # Both checks matter: no "Actions" means it isn't a Hanami action;
    # "Actions" first means there's no namespace to find the policy in.
    def self.parsable?(segments:, actions_index:)
      return false if actions_index.nil?
      return false if actions_index.zero?
      segments.size - 1 - actions_index >= MINIMUM_SEGMENTS_AFTER_ACTIONS
    end
  end
end
