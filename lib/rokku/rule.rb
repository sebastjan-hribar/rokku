# frozen_string_literal: true

module Rokku
  # One action from one allow line. Data objects are read-only, so a rule
  # cannot change after the policy class has loaded.
  #
  #   allow :edit, :update, roles: %w[admin], if: same(:company_id)
  #   # -> Rule(action: :edit,   roles: ["admin"], conditions: [same(:company_id)])
  #   #    Rule(action: :update, roles: ["admin"], conditions: [same(:company_id)])
  #
  # conditions are the record rules after if: (see lib/rokku/conditions.rb).
  # All of them must hold (AND). An empty list means the line has no if:.
  Rule = Data.define(:action, :roles, :conditions) do
    # conditions: is optional, so a line without if: needs no change.
    def initialize(action:, roles:, conditions: [])
      super
    end

    # Does the line name one of these roles?
    def for_roles?(user_roles)
      (roles & user_roles).any?
    end

    # Does the line have an if:?
    def conditional?
      !conditions.empty?
    end

    # Do all the line's conditions hold for this record?
    def matches_record?(user:, record:)
      conditions.all? { |condition| condition.matches?(user: user, record: record) }
    end

    # One where hash per condition, applied one after another (AND).
    def filters(user:)
      conditions.map { |condition| condition.filter(user: user) }
    end
  end
end
