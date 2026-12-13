# frozen_string_literal: true

module Rokku
  # Reads a user's roles.
  #
  # Convention: users have a `roles` array of role names (PostgreSQL text[],
  # at least one role). Anything else is a setup mistake and raises, with a
  # message that says what Rokku expects. No other shapes are accepted.
  module Roles
    # A user object without roles, or with roles that aren't an array, is a
    # setup mistake: raising makes the test suite fail at once, instead of
    # everyone being quietly denied.
    def self.for(user)
      raise Rokku::Error, "#{user.class} has no #roles method. Rokku reads the user's roles from user.roles, an array of role names." unless user.respond_to?(:roles)

      roles = user.roles
      # to_ary instead of is_a?(Array): a PostgreSQL array column may arrive
      # as an array-like object (Sequel::Postgres::PGArray), not a plain Array.
      raise Rokku::Error, "#{user.class}#roles must be an array of role names, got #{roles.inspect}." unless roles.respond_to?(:to_ary)

      roles.to_ary
    end
  end
end
