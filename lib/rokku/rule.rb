# frozen_string_literal: true

module Rokku
  # One action from one allow line. Data objects are read-only, so a rule
  # cannot change after the policy class has loaded.
  #
  #   allow :edit, :update, roles: %w[admin]
  #   # -> Rule(action: :edit, roles: ["admin"]), Rule(action: :update, roles: ["admin"])
  #
  # Phase 3 adds the record conditions (if:).
  Rule = Data.define(:action, :roles)
end
