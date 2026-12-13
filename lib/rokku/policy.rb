# frozen_string_literal: true

module Rokku
  # Parent class for every policy. A policy lists, with allow lines, which
  # roles may run which actions:
  #
  #   module Fsm
  #     module Policies
  #       class WorkOrdersPolicy < Rokku::Policy
  #         allow :index, :show, roles: %w[admin dispatcher technician]
  #         allow :destroy,      roles: %w[admin]
  #         allow :mark_done,    roles: %w[technician]
  #       end
  #     end
  #   end
  #
  # Everything is a class method: a policy holds rules, not state, so it is
  # never instantiated. Each policy class keeps its own rules; a subclass of a
  # policy does not inherit them.
  #
  # How allow lines run: the class body is code. When Ruby loads the file,
  # `allow :index, roles: %w[admin]` inside `class WorkOrdersPolicy` calls
  # WorkOrdersPolicy.allow(:index, roles: ["admin"]), the class method below.
  class Policy
    # YOUR TURN — step 1 of 5. Test: test/rokku/policy_test.rb, describe ".allow"
    #
    # Add one Rule per action to rule_list (given, below):
    #   allow :index, :show, roles: %w[admin]
    #   # rule_list -> [Rule(action: :index, roles: ["admin"]),
    #   #               Rule(action: :show,  roles: ["admin"])]
    #
    # Raise Rokku::Error (plain Error is enough inside module Rokku), starting
    # the message with the policy's name (#{name}), when:
    #   - rule_list is already frozen: the policy was used, and a late allow
    #     line would change rules while requests are checked. The message must
    #     contain "the rules were fixed" and "Put every allow line in the class body"
    #   - there is no action. Message: "allow needs at least one action"
    #   - an action isn't a Symbol. Message: "actions are symbols"
    #   - roles isn't an Array of Strings. Message: "roles is a list of role names"
    # roles: has no default, so a missing roles: is Ruby's own ArgumentError.
    #
    # Until this step is done, every test file fails to load, because the
    # fixture policies (test/support/fixtures.rb) call allow when they load.
    #
    # Direction: one guard clause per mistake, in the order above, then a loop
    # that adds the rules. *actions collects every positional argument into an
    # array. Freeze each rule's roles (roles.dup.freeze), so no rule can change
    # after loading.
    def self.allow(*actions, roles:)
      raise NotImplementedError, "YOUR TURN: Rokku::Policy.allow"
    end

    # The policy's rules. Reading them freezes the list, so nothing can add a
    # rule while requests are being checked. Given.
    def self.rules
      rule_list.freeze
    end

    # YOUR TURN — step 2 of 5. Test: test/rokku/policy_test.rb, describe ".allows?"
    #
    # May any of these roles run this action?
    #   allow :index, roles: %w[admin viewer]
    #   allows?(action: :index, roles: ["viewer"])  # => true
    #   allows?(action: :index, roles: ["guest"])   # => false
    #   allows?(action: :index, roles: [])          # => false
    # Several lines for the same action are OR-ed: one matching line allows.
    #
    # No line at all for the action raises Rokku::Error: a convention break,
    # because an action name with a typo would otherwise lock everyone out
    # silently. The message must contain
    #   "<PolicyName> has no allow line for :<action>" and
    #   "an empty list denies everyone"
    #
    # Direction: read rules (not rule_list, so the list is frozen on first
    # use), keep the rules for this action, raise if none, then ask whether
    # any of them shares a role with roles. You used & for that in phase 1.
    def self.allows?(action:, roles:)
      raise NotImplementedError, "YOUR TURN: Rokku::Policy.allows?"
    end

    # YOUR TURN — step 3 of 5. Test: test/rokku/policy_test.rb, describe ".rules_for"
    #
    # What this role may do, for reading in the console:
    #   WorkOrdersPolicy.rules_for("technician") # => {index: [], show: [], mark_done: []}
    #   WorkOrdersPolicy.rules_for("guest")      # => {}
    # Each value lists the conditions on the record; an empty list means none.
    # Phase 3 fills it in, so for now every value is [].
    #
    # Direction: start with an empty hash, go through rules, and add the
    # rule's action for every rule whose roles include the role. Keys keep
    # the order of the allow lines.
    def self.rules_for(role)
      raise NotImplementedError, "YOUR TURN: Rokku::Policy.rules_for"
    end

    # The list allow adds to, one per policy class (stored on the class itself,
    # not shared with subclasses). Given.
    def self.rule_list
      @rule_list ||= []
    end
    private_class_method :rule_list
  end
end
