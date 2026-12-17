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
  # The message names the allow line for logs (and, for fields, what was
  # refused); user-facing text comes from i18n.
  #   "Not authorized: Fsm::Policies::UsersPolicy (allow :update)"
  #   "Not authorized: Fsm::Policies::UsersPolicy (allow :update): field company_id"
  class NotAuthorized < Error
    attr_reader :check, :detail

    def initialize(check = nil, detail = nil)
      @check = check
      @detail = detail
      message = check ? "Not authorized: #{check}" : "Not authorized"
      message = "#{message}: #{detail}" if detail
      super(message)
    end
  end

  # The policy class Rokku expects for an action doesn't exist. This is a
  # setup error, so it is raised even by authorized? instead of being turned
  # into a silent denial. The message names the class Rokku looked for.
  class PolicyNotFound < Error
    attr_reader :policy_name, :action_class_name

    def initialize(policy_name:, action_class_name:)
      @policy_name = policy_name
      @action_class_name = action_class_name
      super(
        "No policy found for #{action_class_name}. Expected #{policy_name}. " \
        "Create it in app/policies/ (or the slice's policies/ folder)."
      )
    end
  end

  # The action's class name does not follow <Namespace>::Actions::<Resource>::<Action>,
  # so Rokku cannot read the policy from it. The class has to be renamed.
  class TargetNotInferable < Error; end
end
