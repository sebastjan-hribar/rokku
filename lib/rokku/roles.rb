# frozen_string_literal: true

module Rokku
  # Reads a user's roles into an array of strings.
  #
  # House conventions give users a `roles` array (PostgreSQL text[], at least
  # one role), so Rokku reads user.roles and nothing else. A single string is
  # still accepted, because Rokku 2 apps may pass one.
  module Roles
    # YOUR TURN (fix 7) — step 1 of 6. Test: test/rokku/roles_test.rb
    #
    # Return user.roles as an array of strings, whatever shape it came in:
    #   ["admin", "dispatcher"] -> ["admin", "dispatcher"]
    #   "admin"                 -> ["admin"]
    #   ["admin", :viewer]      -> ["admin", "viewer"]
    #   nil                     -> []
    #   ["admin", nil, ""]      -> ["admin"]
    #
    # A user object without a roles method is a setup mistake: raise
    # Rokku::Error (inside module Rokku, plain Error is enough). The message
    # must contain "<UserClass> has no #roles method". Never fall back to a
    # single role column.
    #
    # Direction: a guard clause for the missing method first; ask the object
    # whether it has the method before you call it. Then make the value an
    # array whatever it is, and clean it up in a few named steps, not one
    # long chain.
    def self.for(user)
      raise NotImplementedError, "YOUR TURN (fix 7): Rokku::Roles.for"
    end
  end
end
