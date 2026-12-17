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
    #   # rule_list -> [Rule(action: :index, roles: ["admin"], conditions: []),
    #   #               Rule(action: :show,  roles: ["admin"], conditions: [])]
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

    # The role check: may any of these roles run this action at all?
    # Conditions are not looked at, so a technician with only
    #   allow :update, roles: %w[technician], if: owner(:technician_id)
    # passes here (the before hook). The record check, allows_record?, comes
    # once the action has loaded the record.
    #   allow :index, roles: %w[admin viewer]
    #   allows?(action: :index, roles: ["viewer"])  # => true
    #   allows?(action: :index, roles: ["guest"])   # => false
    def self.allows?(action:, roles:)
      # Why any?: several lines for one action are OR-ed. any? stops at the
      # first line that shares a role with the user and is false if none does.
      # An empty role list or a user with no roles shares nothing, so denies.
      lines_for!(action).any? { |rule| rule.for_roles?(roles) }
    end

    # The record check: may this user run this action on this record?
    # A line allows when it names one of the roles AND all its conditions
    # hold for the record. Several lines are OR-ed, as in allows?.
    #   allow :update, roles: %w[technician], if: owner(:technician_id)
    #   allows_record?(action: :update, user: tech, roles: tech.roles, record: own_order) # => true
    def self.allows_record?(action:, user:, roles:, record:)
      lines_for!(action).any? do |rule|
        # Why for_roles? first: && stops at the first false, so the record is
        # only read for lines that apply to this user's roles.
        rule.for_roles?(roles) && rule.matches_record?(user: user, record: record)
      end
    end

    # The list filter for index: a lambda the repo calls with its relation.
    #   no index line for the roles  -> no rows (where(false))
    #   a line without if:           -> every row (relation unchanged)
    #   lines with if:               -> each line's where hashes (AND),
    #                                   lines joined with union (OR)
    # Used through index_scope(user) in an action:
    #   users = user_repo.all_by_name(scope: index_scope(current_user))
    def self.index_filter(user:, roles:)
      matching_lines = lines_for!(:index).select { |rule| rule.for_roles?(roles) }

      # Why where(false): a role with no index line must see nothing. The
      # repo still gets a relation, so its own code needs no special case.
      if matching_lines.empty?
        return ->(relation) { relation.where(false) }
      end

      # Why: one line without if: allows every record, and OR with anything
      # else is still everything.
      if matching_lines.any? { |rule| !rule.conditional? }
        return ->(relation) { relation }
      end

      # Why read the user's values now, not inside the lambda: a missing
      # attribute (e.g. user.project_ids not loaded) raises in the action,
      # where the stack trace points at the cause, not later inside the repo.
      filters_per_line = matching_lines.map { |rule| rule.filters(user: user) }

      lambda do |relation|
        # One relation per line: its where calls one after another (AND).
        line_relations = filters_per_line.map do |filters|
          line_relation = relation
          filters.each { |filter| line_relation = line_relation.where(filter) }
          line_relation
        end

        # Lines joined with union (OR). With one line there is nothing to join.
        combined = line_relations.first
        line_relations.drop(1).each { |line_relation| combined = combined.union(line_relation) }
        combined
      end
    end

    # What this role may do, for reading in the console:
    #   WorkOrdersPolicy.rules_for("technician")
    #   # => {index: [[owner(:technician_id)]], show: [[owner(:technician_id)]], mark_done: [[]]}
    #   WorkOrdersPolicy.rules_for("guest")      # => {}
    # Each value has one group of conditions per allow line: OR between the
    # groups, AND inside a group. [[]] is a line without if:.
    def self.rules_for(role)
      result = {}
      rules.each do |rule|
        next unless rule.roles.include?(role)

        # Why a hash: an action appears once, in the order of the allow
        # lines; each further line for it adds one more group.
        result[rule.action] = [] unless result.key?(rule.action)
        result[rule.action] << rule.conditions
      end
      result
    end

    # The lines for one action. None is a convention break: the policy forgot
    # the action, or its name has a typo.
    def self.lines_for!(action)
      # Why rules, not rule_list: reading rules freezes the list on first use.
      lines = rules.select { |rule| rule.action == action }

      # Why raise instead of deny: denying would lock everyone out silently;
      # the error says which line to add.
      if lines.empty?
        raise Rokku::Error, "#{name} has no allow line for :#{action}. Add allow :#{action}, roles: %w[...]; an empty list denies everyone."
      end

      lines
    end
    private_class_method :lines_for!

    # The list allow adds to, one per policy class (stored on the class itself,
    # not shared with subclasses).
    def self.rule_list
      @rule_list ||= []
    end
    private_class_method :rule_list
  end
end
