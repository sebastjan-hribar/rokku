# frozen_string_literal: true

module Rokku
  # Reads a user's roles into an array of strings.
  #
  # House conventions give users a `roles` array (PostgreSQL text[], at least
  # one role), so Rokku reads user.roles and nothing else. A single string is
  # still accepted, because Rokku 2 apps may pass one.
  module Roles
    # If a user object doesn't have the method roles, that is a setup mistake
    # and it should be raised, rather than denied.
    # An app with a misconfigured user struct then fails its tests at once,
    # instead of quietly denying everyone.
    #
    # The Array(key) with chained map and reject then takes care of any elements
    # being empty strings, nil or symbols.
    def self.for(user)
      raise Rokku::Error, "#{user.class} has no #roles method" unless user.respond_to?(:roles)
      Array(user.roles)
        .map { |role| role.to_s }
        .reject { |role| role == "" }
    end
  end
end
