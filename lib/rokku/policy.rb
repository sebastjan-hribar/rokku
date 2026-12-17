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
    # owner, same, within and state (lib/rokku/rule_types.rb), so they can be
    # written after if: in a policy's class body.
    extend RuleTypes

    # Adds one Rule per action to rule_list:
    #   allow :index, :show, roles: %w[admin]
    #   # rule_list -> [Rule(action: :index, roles: ["admin"]),
    #   #               Rule(action: :show,  roles: ["admin"])]
    # A missing roles: is Ruby's own ArgumentError (the keyword has no default).
    #
    # if: is optional: one rule type, or a list of them (all must hold).
    #   allow :update, roles: %w[technician], if: owner(:technician_id)
    # It arrives in options because `if` is a Ruby keyword and can't be a
    # plain parameter name.
    def self.allow(*actions, roles:, **options)
      # Why: rules freeze on first use. A late allow line (a stray call in an
      # action, a file that reopens the class) would change who may do what
      # while requests are being checked. Without this guard Ruby would raise a
      # FrozenError that says nothing about policies.
      if rule_list.frozen?
        raise Rokku::Error, "#{name}: the rules were fixed. Put every allow line in the class body."
      end

      # Why: `allow roles: %w[admin]` would silently add nothing.
      if actions.empty?
        raise Rokku::Error, "Allow needs at least one action."
      end

      # Why: actions are compared with ActionName's symbols (:mark_done), so
      # allow "mark_done" would never match and deny everyone without a word.
      actions.each do |action|
        unless action.is_a?(Symbol)
          raise Rokku::Error, "Actions are symbols; e.g. allow :index. Got #{action.inspect}."
        end
      end

      # Why: user roles come from a text[] column, so they are strings.
      # roles: "admin" or roles: [:admin] would never match anyone.
      unless roles.is_a?(Array) && roles.all?(String)
        raise Rokku::Error, "#{name}: roles is a list of role names, e.g. roles: %w[admin dispatcher]. Got #{roles.inspect}."
      end

      # Why: a typo such as iff: or roels: would otherwise be ignored silently.
      unknown_options = options.keys - [:if]
      unless unknown_options.empty?
        raise Rokku::Error, "#{name}: allow takes roles: and if:. Got #{unknown_options.inspect}."
      end

      # Why: one rule type or a list; a single one becomes a list of one, so
      # the rest of Rokku only ever deals with lists.
      conditions = options.fetch(:if, [])
      conditions = [conditions] unless conditions.is_a?(Array)

      # Why: anything else after if: (a lambda, a symbol) could not be checked
      # against a record or turned into a list filter.
      invalid_conditions = conditions.reject { |condition| Conditions.condition?(condition) }
      unless invalid_conditions.empty?
        raise Rokku::Error, "#{name}: if: takes owner(:column), same(:column), within(:column_id) or state(:column, [...]). Got #{invalid_conditions.inspect}."
      end

      # Why dup.freeze: each rule gets its own read-only copy, so freezing it
      # can't freeze an array the policy author still uses (e.g. a shared
      # OFFICE_ROLES constant), and nothing can add a role or a condition to
      # a rule later.
      actions.each do |action|
        rule_list << Rule.new(action: action, roles: roles.dup.freeze, conditions: conditions.dup.freeze)
      end
    end

    # The policy's rules. Reading them freezes the list, so nothing can add a
    # rule while requests are being checked.
    def self.rules
      rule_list.freeze
    end

    # May any of these roles run this action?
    #   allow :index, roles: %w[admin viewer]
    #   allows?(action: :index, roles: ["viewer"])  # => true
    #   allows?(action: :index, roles: ["guest"])   # => false
    def self.allows?(action:, roles:)
      # Why rules, not rule_list: reading rules freezes the list on first use.
      rules_for_action = rules.select { |rule| rule.action == action }

      # Why raise instead of deny: no line at all means the policy forgot the
      # action (or the action name has a typo). Denying would lock everyone
      # out silently; the error says which line to add.
      if rules_for_action.empty?
        raise Rokku::Error, "#{name} has no allow line for :#{action}. Add allow :#{action}, roles: %w[...]; an empty list denies everyone."
      end

      # Why any?: several lines for one action are OR-ed. any? stops at the
      # first line that shares a role with the user and is false if none does.
      # An empty role list or a user with no roles shares nothing, so denies.
      rules_for_action.any? { |rule| (rule.roles & roles).any? }
    end

    # What this role may do, for reading in the console:
    #   WorkOrdersPolicy.rules_for("technician") # => {index: [], show: [], mark_done: []}
    #   WorkOrdersPolicy.rules_for("guest")      # => {}
    def self.rules_for(role)
      result = {}
      rules.each do |rule|
        # Why a hash: two lines for the same action set the same key, so an
        # action appears once, in the order of the allow lines. The value is
        # the record conditions, empty until phase 3 adds them.
        if rule.roles.include?(role)
          result[rule.action] = []
        end
      end
      result
    end

    # The list allow adds to, one per policy class (stored on the class itself,
    # not shared with subclasses).
    def self.rule_list
      @rule_list ||= []
    end
    private_class_method :rule_list
  end
end
