# frozen_string_literal: true

module Rokku
  # Finds the policy class from namespace + resource (the standard pattern).
  # Skipped when authorized? / authorize! get a policy: argument.
  #
  # Order (first hit wins):
  #   1. <Ns>::Policies::<ResourceJoined>Policy   e.g. Fsm::Policies::AdminUsersPolicy
  #   2. <Ns>::Policies::<Res>::<Last>Policy      e.g. Fsm::Policies::Admin::UsersPolicy (nested only)
  #   3. <Ns>::<ResourceJoined>Policy             e.g. Fsm::AdminUsersPolicy (Rokku 2 layout)
  #
  # 1 and 2 match where Hanami's autoloader expects files in app/policies/;
  # 3 keeps Rokku 2 apps working until their policies are moved.
  module PolicyLookup
    # YOUR TURN (fix 4) — step 3 of 6. Test: test/rokku/policy_lookup_test.rb
    #
    # Return the constant names to try, as strings, in the order above.
    #   namespace "Fsm", resource ["Tasks"]
    #     -> ["Fsm::Policies::TasksPolicy", "Fsm::TasksPolicy"]
    #   namespace "Fsm", resource ["Admin", "Users"]
    #     -> ["Fsm::Policies::AdminUsersPolicy", "Fsm::Policies::Admin::UsersPolicy", "Fsm::AdminUsersPolicy"]
    #
    # Direction: build the joined name once; add the nested form only when
    # the resource has more than one part.
    def self.candidates(namespace:, resource:)
      raise NotImplementedError, "YOUR TURN (fix 4): Rokku::PolicyLookup.candidates"
    end

    # YOUR TURN (fix 3), same step.
    #
    # Try each candidate with resolve; return the first class found.
    # None found: raise PolicyNotFound (see errors.rb for its keywords).
    # A missing policy is a setup error, so it raises instead of denying.
    #
    # Direction: a loop with an early return, then the raise.
    def self.find!(namespace:, resource:, action_class_name:)
      raise NotImplementedError, "YOUR TURN (fix 3): Rokku::PolicyLookup.find!"
    end

    # YOUR TURN (fix 4), same step.
    #
    # Turn "Fsm::Policies::TasksPolicy" into the class, or return nil when
    # it doesn't exist. Two traps the tests check:
    #   - Object.const_get("Fsm::Policies::TasksPolicy") also accepts a
    #     top-level ::TasksPolicy, which is the wrong policy. Walk the name
    #     one segment at a time and don't look in parent scopes.
    #   - With Zeitwerk (Hanami's autoloader) a policy file may not be loaded
    #     yet. Ask whether the constant is defined before you get it, so a
    #     real error inside a policy file still raises instead of looking
    #     like "not found".
    #
    # Direction: start at Object, step into one segment per loop pass. Look up
    # const_defined? and const_get, and what their second argument does.
    def self.resolve(name)
      raise NotImplementedError, "YOUR TURN (fix 4): Rokku::PolicyLookup.resolve"
    end
  end
end
