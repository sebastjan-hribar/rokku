# frozen_string_literal: true

module Rokku
  # Calls a Rokku 2 style policy: Policy.new(roles).<permission>
  #
  # Phase 2 adds Rokku::Policy (the allow DSL); this module then becomes the
  # adapter that keeps old policies working.
  module LegacyCheck
    # YOUR TURN (fixes 2 and 3) — step 4 of 6. Tests: the "fix 2" and "fix 3"
    # describes in test/rokku/authorized_test.rb
    #
    # check is a Rokku::Check (check.rb): policy_class, permission (a symbol
    # such as :update?, or nil), action_class_name. Return true or false.
    #
    #   - permission is nil (a custom action like Archive without
    #     permission:) -> warn and deny. The warning must contain
    #     "not a REST action" and "permission:".
    #   - the policy has no such method -> warn "<PolicyClass> has no
    #     <permission> method" and deny.
    #   - otherwise call that method on Policy.new(roles) and turn the answer
    #     into true or false. The symbol comes from RestActions::PERMISSIONS
    #     or from the caller's own code, never built here; say so in a comment.
    #   - fix 2: a policy whose role list is still commented out raises
    #     NoMethodError. Deny that one case (warn "<check>: the role list is
    #     not set"), and let every other NoMethodError through.
    #
    # Direction: guard clauses first, then the call, then a rescue for the
    # one error. Before writing the rescue, run this in irb and look closely
    # at what happens:
    #   (nil & ["admin"]).any?
    # The error has receiver and name methods; commented_out_role_list?
    # (below) uses them to recognise exactly this case.
    def self.call(check:, roles:)
      raise NotImplementedError, "YOUR TURN (fixes 2 and 3): Rokku::LegacyCheck.call"
    end

    # YOUR TURN (fix 2), same step.
    #
    # True only for the error that (nil & roles).any? raises.
    def self.commented_out_role_list?(error)
      raise NotImplementedError, "YOUR TURN (fix 2): Rokku::LegacyCheck.commented_out_role_list?"
    end
  end
end
