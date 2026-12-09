# frozen_string_literal: true

module Rokku
  # Common parent, so an app can rescue every Rokku error in one place.
  class Error < StandardError; end

  # No user in the session. Apps usually redirect to sign-in, not show 403.
  class NotSignedIn < Error
    def initialize(message = "Not signed in")
      super
    end
  end

  # Signed in, but not allowed. Apps map this to 403.
  # The message names the policy method for logs; user-facing text comes from i18n.
  class NotAuthorized < Error
    attr_reader :check

    def initialize(check = nil)
      @check = check
      super(check ? "Not authorized: #{check}" : "Not authorized")
    end
  end

  # No policy class exists under any of the names Rokku tried. This is a setup
  # error, so it is raised even by authorized? instead of being turned into a
  # silent denial. The message lists every name tried.
  class PolicyNotFound < Error
    attr_reader :candidates, :action_class_name

    def initialize(candidates:, action_class_name:)
      @candidates = candidates
      @action_class_name = action_class_name
      super(
        "No policy found for #{action_class_name}. Looked for: #{candidates.join(", ")}. " \
        "Create one of them, or pass policy: for this action."
      )
    end
  end

  # The action's class name does not follow <Namespace>::Actions::<Resource>::<Action>,
  # so Rokku cannot read the policy from it. Pass policy: and action: (or permission:).
  class TargetNotInferable < Error; end
end
