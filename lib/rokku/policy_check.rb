# frozen_string_literal: true

module Rokku
  # Runs one check against its policy and returns true or false.
  # A class that isn't a Rokku::Policy (e.g. a Rokku 2 policy with role
  # lists) raises: Rokku 3 reads only allow lines.
  #
  # Replaces phase 1's LegacyCheck; lib/rokku.rb now calls PolicyCheck.call.
  module PolicyCheck
    # YOUR TURN — step 4 of 5. Test: test/rokku/policy_check_test.rb,
    # then authorized_test.rb and authorize_bang_test.rb go green too.
    #
    # check.policy_class is whatever PolicyLookup found under that name, and
    # check.action is the action name (:mark_done).
    #
    # If check.policy_class is not a class that inherits from Rokku::Policy,
    # raise Rokku::Error. The message must contain
    #   "<PolicyClass> is not a Rokku 3 policy" and an example line
    #   "allow :index, roles: %w[admin]"
    # so the developer knows what to rewrite. A module found under the
    # policy's name must raise too.
    # Otherwise return what the policy's allows? says.
    #
    # Direction: one guard clause, then one line. `A < B` is true when class
    # A inherits from B, but only works when A is a class: check that first
    # with is_a?(Class).
    def self.call(check:, roles:)
      raise NotImplementedError, "YOUR TURN: Rokku::PolicyCheck.call"
    end
  end
end
