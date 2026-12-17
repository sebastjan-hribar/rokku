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

      # Why: `allow roles: %w[admin]` would silently add nothing, and
      # allow "mark_done" would never match ActionName's :mark_done and deny
      # everyone without a word.
      Validate.actions!(actions: actions, owner: name, line: "allow")

      # Why: user roles come from a text[] column, so they are strings.
      # roles: "admin" or roles: [:admin] would never match anyone.
      Validate.roles!(roles: roles, owner: name)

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

    # The policy's rules. Reading them freezes the lists (allow, permit and
    # permit_values lines together), so nothing can add a rule while requests
    # are being checked.
    def self.rules
      freeze_all_rules
      rule_list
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

    # --- Fields (permit, permit_values) -------------------------------------

    # Which fields these roles may set in these actions. Default deny: a field
    # that no permit line names can't be set by anyone.
    #   permit :create, :update, fields: %i[name surname email], roles: %w[company_admin translator]
    #   permit :create, :update, fields: %i[company_id], roles: %w[super_admin]
    def self.permit(*actions, fields:, roles:)
      # Why: the same reason as in allow: a late line would change the rules
      # while requests are being checked.
      if rule_list.frozen?
        raise Rokku::Error, "#{name}: the rules were fixed. Put every permit line in the class body."
      end

      Validate.actions!(actions: actions, owner: name, line: "permit")

      # Why symbols: Hanami's params use symbol keys (user[:email]).
      unless fields.is_a?(Array) && !fields.empty? && fields.all?(Symbol)
        raise Rokku::Error, "#{name}: fields is a list of symbols, e.g. fields: %i[name email]. Got #{fields.inspect}."
      end

      Validate.roles!(roles: roles, owner: name)

      actions.each do |action|
        field_rule_list << FieldRule.new(action: action, fields: fields.dup.freeze, roles: roles.dup.freeze)
      end
    end

    # Which values these roles may give one field. A field without
    # permit_values lines takes any value; once it has one, a role without a
    # line may set no value at all (default deny).
    #   permit_values :roles, roles: %w[company_admin], only: %w[company_admin company_pm translator]
    def self.permit_values(field, roles:, only:)
      if rule_list.frozen?
        raise Rokku::Error, "#{name}: the rules were fixed. Put every permit_values line in the class body."
      end

      unless field.is_a?(Symbol)
        raise Rokku::Error, "#{name}: permit_values takes a field symbol, e.g. permit_values :roles. Got #{field.inspect}."
      end

      Validate.roles!(roles: roles, owner: name)

      unless only.is_a?(Array) && !only.empty?
        raise Rokku::Error, "#{name}: only is a list of allowed values, e.g. only: %w[company_pm translator]. Got #{only.inspect}."
      end

      value_rule_list << ValueRule.new(field: field, roles: roles.dup.freeze, values: only.dup.freeze)
    end

    def self.field_rules
      freeze_all_rules
      field_rule_list
    end

    def self.value_rules
      freeze_all_rules
      value_rule_list
    end

    # The fields these roles may set in this action, in the order of the
    # permit lines, each once.
    def self.permitted_fields(action:, roles:)
      fields = []
      field_rules.each do |rule|
        next unless rule.action == action && rule.for_roles?(roles)

        rule.fields.each { |field| fields << field unless fields.include?(field) }
      end
      fields
    end

    # The values these roles may give a field, or nil when the field has no
    # permit_values lines (any value).
    def self.permitted_values(field:, roles:)
      lines = value_rules.select { |rule| rule.field == field }
      return nil if lines.empty?

      values = []
      lines.each do |rule|
        next unless rule.for_roles?(roles)

        rule.values.each { |value| values << value unless values.include?(value) }
      end
      values
    end

    # What the form for this action may show: the fields, and the allowed
    # values for the fields that have permit_values lines.
    def self.field_permissions(action:, roles:)
      fields = permitted_fields(action: action, roles: roles)
      values = {}
      fields.each do |field|
        allowed = permitted_values(field: field, roles: roles)
        values[field] = allowed unless allowed.nil?
      end
      FieldPermissions.new(fields: fields.freeze, values: values.freeze)
    end

    # Checks submitted params against the permit lines. Returns nil when
    # everything is allowed, otherwise what was refused, for the error:
    #   "field company_id"  or  "value \"super_admin\" for roles"
    # Why refuse instead of dropping the key: the form never offers a field
    # the role may not set, so its presence means a crafted request.
    def self.params_problem(action:, roles:, params:)
      fields = permitted_fields(action: action, roles: roles)

      params.each do |field, value|
        return "field #{field}" unless fields.include?(field)

        allowed = permitted_values(field: field, roles: roles)
        next if allowed.nil?

        # Why: a checkbox list (roles[]) arrives as an array; a select as one value.
        submitted = value.is_a?(Array) ? value : [value]
        submitted.each do |one_value|
          return "value #{one_value.inspect} for #{field}" unless allowed.include?(one_value)
        end
      end

      nil
    end

    # What this role may set, for reading in the console (the permit lines):
    #   UsersPolicy.fields_for("company_admin")
    #   # => {create: [:name, :surname, :email, :roles, :active], update: [...]}
    def self.fields_for(role)
      result = {}
      field_rules.each do |rule|
        next unless rule.roles.include?(role)

        result[rule.action] = [] unless result.key?(rule.action)
        rule.fields.each { |field| result[rule.action] << field unless result[rule.action].include?(field) }
      end
      result
    end

    # Which values this role may give, for reading in the console (the
    # permit_values lines). A field that isn't listed takes any value.
    #   UsersPolicy.values_for("company_admin") # => {roles: ["company_admin", "company_pm", "translator"]}
    def self.values_for(role)
      result = {}
      value_rules.each do |rule|
        next unless rule.roles.include?(role)

        result[rule.field] = [] unless result.key?(rule.field)
        rule.values.each { |value| result[rule.field] << value unless result[rule.field].include?(value) }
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

    # The lists allow, permit and permit_values add to, one set per policy
    # class (stored on the class itself, not shared with subclasses).
    def self.rule_list
      @rule_list ||= []
    end
    private_class_method :rule_list

    def self.field_rule_list
      @field_rule_list ||= []
    end
    private_class_method :field_rule_list

    def self.value_rule_list
      @value_rule_list ||= []
    end
    private_class_method :value_rule_list

    # All three lists freeze together, the first time any rule is read.
    def self.freeze_all_rules
      rule_list.freeze
      field_rule_list.freeze
      value_rule_list.freeze
    end
    private_class_method :freeze_all_rules
  end
end
