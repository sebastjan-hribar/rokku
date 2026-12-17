# frozen_string_literal: true

module Rokku
  # YOUR TURN — steps 2 and 3 of 8 (step 1 is allow in your policy.rb).
  #   Step 2: matches? in all four  Test: test/rokku/conditions_test.rb (the matches tests)
  #   Step 3: filter in all four    Test: test/rokku/conditions_test.rb (the filter tests)
  #
  # Each method is two to four lines. Read values only with the helpers at
  # the bottom of this file:
  #   Conditions.read(user, :id, "user")              -> user.id
  #   Conditions.read(record, column, "record")       -> e.g. record.technician_id
  #   Conditions.read_list(user, list_name)           -> e.g. user.project_ids (an array)
  # They raise a clear Rokku::Error when the repo didn't load the attribute.
  # column (and values, for State) come from Data.define: inside a method
  # they are plain method calls, like Check's policy_class.
  #
  # The nil rule (Owner, Same): read the user's value first; if it is nil,
  # matches? returns false and filter returns {column => []}. Otherwise
  # matches? compares and filter returns {column => the user's value}.
  # Within and State need no nil rule: an empty list already matches nothing.
  #
  # The four record rule types used after if: in an allow line. Each one
  # answers two questions about the same rule, so a record check and a list
  # filter can never disagree:
  #
  #   matches?(user:, record:)  one record   (authorize!(user, record))
  #   filter(user:)             a where hash (index_scope)
  #
  # A nil value on the user never matches: a user without a company must not
  # see the records that have no company either. In a filter it becomes an
  # empty list ({company_id: []}), which SQL turns into "no rows".
  module Conditions
    # owner(:technician_id): the record belongs to the user.
    #   record.technician_id == user.id
    Owner = Data.define(:column) do
      def matches?(user:, record:)
        user_id = Conditions.read(user, :id, "user")
        return false if user_id.nil?
        record_value = Conditions.read(record, column, "record")
        record_value == user_id
      end

      def filter(user:)
        user_id = Conditions.read(user, :id, "user")
        return {column => []} if user_id.nil?
        {column => user_id}
      end

      def inspect
        "owner(:#{column})"
      end
    end

    # same(:company_id): the record and the user share a value.
    #   record.company_id == user.company_id
    Same = Data.define(:column) do
      def matches?(user:, record:)
        user_value = Conditions.read(user, column, "user")
        return false if user_value.nil?
        record_value = Conditions.read(record, column, "record")
        record_value == user_value
      end

      def filter(user:)
        user_value = Conditions.read(user, column, "user")
        return {column => []} if user_value.nil?
        {column => user_value}
      end

      def inspect
        "same(:#{column})"
      end
    end

    # within(:project_id): the record's value is in the user's list, which is
    # the same name with _ids (project_id -> user.project_ids).
    #   user.project_ids.include?(record.project_id)
    Within = Data.define(:column) do
      def matches?(user:, record:)
        user_list_values = Conditions.read_list(user, list_name)
        user_list_values.include?(Conditions.read(record, column, "record"))
      end

      def filter(user:)
        user_list_values = Conditions.read_list(user, list_name)
        {column => user_list_values}
      end

      # :project_id -> :project_ids
      def list_name
        :"#{column.to_s.delete_suffix("_id")}_ids"
      end

      def inspect
        "within(:#{column})"
      end
    end

    # state(:status, %w[open]): the record's value is one of the listed ones.
    #   %w[open].include?(record.status)
    State = Data.define(:column, :values) do
      def matches?(user:, record:)
        record_value = Conditions.read(record, column, "record")
        values.include?(record_value)
      end

      def filter(user:)
        {column => values}
      end

      def inspect
        "state(:#{column}, #{values.inspect})"
      end
    end

    KINDS = [Owner, Same, Within, State].freeze

    # Is this one of the four rule types? (used by allow to check if:)
    def self.condition?(object)
      KINDS.any? { |kind| object.is_a?(kind) }
    end

    # Reads one attribute from the user or the record. Rules never query the
    # database, so a missing attribute means the repo didn't load it.
    # public_send calls the method named by the symbol: record.technician_id.
    def self.read(object, attribute, label)
      unless object.respond_to?(attribute)
        raise Error, "The #{label} (#{object.class}) has no #{attribute}. Rules never query the database: load it in the repo."
      end

      object.public_send(attribute)
    end

    # Reads the user's list for within. Missing or nil raises: an empty list
    # must be written as [] on purpose, not happen by accident.
    def self.read_list(user, list_name)
      list = read(user, list_name, "user")
      unless list.respond_to?(:to_ary)
        raise Error, "user.#{list_name} must be an array (within reads it). Got #{list.inspect}."
      end

      list.to_ary
    end
  end
end
