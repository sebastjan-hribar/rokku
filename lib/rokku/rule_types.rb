# frozen_string_literal: true

module Rokku
  # The words you write after if: in a policy. Rokku::Policy extends this
  # module, so inside a policy's class body these are plain method calls:
  #
  #   allow :update, roles: %w[technician],
  #     if: [owner(:technician_id), state(:status, %w[open in_progress])]
  #
  # Each one checks its arguments while the policy loads and returns a
  # condition from lib/rokku/conditions.rb. A list after if: means all of
  # them must hold (AND).
  module RuleTypes
    private

    # The record belongs to the user: record.technician_id == user.id
    def owner(column)
      Conditions::Owner.new(column: rule_column!(column))
    end

    # The record and the user share a value: record.company_id == user.company_id
    def same(column)
      Conditions::Same.new(column: rule_column!(column))
    end

    # The record's value is in the user's list: user.project_ids.include?(record.project_id)
    def within(column)
      rule_column!(column)
      unless column.end_with?("_id")
        raise Error, "#{name}: within reads user.<name>_ids, so its column ends in _id, e.g. within(:project_id). Got :#{column}."
      end

      Conditions::Within.new(column: column)
    end

    # The record's value is one of these: %w[open].include?(record.status)
    def state(column, values)
      rule_column!(column)
      unless values.is_a?(Array) && !values.empty?
        raise Error, "#{name}: state needs a list of values, e.g. state(:status, %w[open]). Got #{values.inspect}."
      end

      Conditions::State.new(column: column, values: values.dup.freeze)
    end

    def rule_column!(column)
      unless column.is_a?(Symbol)
        raise Error, "#{name}: a rule's column is a symbol, e.g. owner(:technician_id). Got #{column.inspect}."
      end

      column
    end
  end
end
