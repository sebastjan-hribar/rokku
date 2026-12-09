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

    # YOUR TURN (fix 6) — step 2 of 6. Test: test/rokku/target_test.rb
    #
    # Split the class name into a Target:
    #   "Fsm::Actions::WorkOrders::Update"  -> namespace "Fsm", resource ["WorkOrders"], action "Update"
    #   "Fsm::Actions::Admin::Users::Index" -> namespace "Fsm", resource ["Admin", "Users"], action "Index"
    # Rokku 2 used fixed positions (split("::")[2] and [3]), which is why
    # nested actions picked the wrong policy. Anchor on the "Actions" segment
    # instead: namespace = everything before it, action = the last segment,
    # resource = everything in between.
    #
    # When parsable? says no, raise TargetNotInferable. The message must
    # contain the class name and the word "policy:" (the tests check both).
    # class_name can be nil (an anonymous class).
    #
    # Direction: split into segments, find where "Actions" is, check with
    # parsable?, then take slices of the array.
    def self.from_class_name(class_name)
      raise NotImplementedError, "YOUR TURN (fix 6): Rokku::Target.from_class_name"
    end

    # YOUR TURN (fix 6), same step.
    #
    # True when there is at least one segment before "Actions" and at least
    # MINIMUM_SEGMENTS_AFTER_ACTIONS after it. actions_index is nil when
    # "Actions" isn't in the name at all.
    #
    # Direction: one guard clause per way it can fail, then one comparison.
    def self.parsable?(segments:, actions_index:)
      raise NotImplementedError, "YOUR TURN (fix 6): Rokku::Target.parsable?"
    end
  end
end
