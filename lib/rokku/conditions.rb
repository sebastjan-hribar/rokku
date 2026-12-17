# frozen_string_literal: true

module Rokku
  # Read values only through the helpers at the bottom of this file
  # (Conditions.read, Conditions.read_list): they raise a clear Rokku::Error
  # when the repo didn't load an attribute. column (and values, for State)
  # come from Data.define and are plain method calls inside each method.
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
        user_id = Conditions.read(object: user, attribute: :id, label: "user")
        return false if user_id.nil?

        record_value = Conditions.read(object: record, attribute: column, label: "record")
        record_value == user_id
      end

      def filter(user:)
        user_id = Conditions.read(object: user, attribute: :id, label: "user")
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
        user_value = Conditions.read(object: user, attribute: column, label: "user")
        return false if user_value.nil?

        record_value = Conditions.read(object: record, attribute: column, label: "record")
        record_value == user_value
      end

      def filter(user:)
        user_value = Conditions.read(object: user, attribute: column, label: "user")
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
        user_list_values = Conditions.read_list(user: user, list_name: list_name)
        record_value = Conditions.read(object: record, attribute: column, label: "record")
        user_list_values.include?(record_value)
      end

      # Why no nil rule: read_list raises on nil, and an empty list already
      # matches no rows (project_id IN ()).
      def filter(user:)
        user_list_values = Conditions.read_list(user: user, list_name: list_name)
        {column => user_list_values}
      end

      # :project_id -> :project_ids. A documented exception to Explicit over
      # magic, like the action name: the user's list is found by a naming
      # rule (the column without _id, plus _ids), and read with public_send.
      # rule_types.rb checks the column ends in _id; read raises if the user
      # has no such list.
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
      # Why user: when it's unused: Rule calls matches? and filter the same way
      # on every rule type, without knowing which one it holds.
      def matches?(user:, record:)
        record_value = Conditions.read(object: record, attribute: column, label: "record")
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
    def self.read(object:, attribute:, label:)
      unless object.respond_to?(attribute)
        raise Error, "The #{label} (#{object.class}) has no #{attribute}. Rules never query the database: load it in the repo."
      end

      object.public_send(attribute)
    end

    # Reads the user's list for within. Missing or nil raises: an empty list
    # must be written as [] on purpose, not happen by accident.
    def self.read_list(user:, list_name:)
      list = read(object: user, attribute: list_name, label: "user")
      unless list.respond_to?(:to_ary)
        raise Error, "user.#{list_name} must be an array (within reads it). Got #{list.inspect}."
      end

      list.to_ary
    end
  end
end
