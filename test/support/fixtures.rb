# frozen_string_literal: true

# Plain Ruby stand-ins for Hanami users, actions and policies.
# No Hanami is loaded: Rokku must work from class names alone.

# House-convention user: a roles array (a string still works for Rokku 2 apps).
RolesUser = Data.define(:id, :roles)
# No roles method at all: a setup mistake, Rokku raises.
NoRolesUser = Data.define(:id)

# Base for fake actions. Hanami actions call authorized?/authorize! from
# inside the instance; the tests call them from outside, so make them public.
class FakeAction
  include Hanami::Rokku

  public :authorized?, :authorize!
end

module Testapp
  module Actions
    module Tasks
      class New < FakeAction; end

      class Edit < FakeAction; end

      class Destroy < FakeAction; end

      class Archive < FakeAction; end

      class MarkDone < FakeAction; end
    end

    module Reports
      class Index < FakeAction; end
    end

    module Projects
      class Index < FakeAction; end
    end

    module Orphans
      class Index < FakeAction; end
    end

    module Admin
      module Users
        class Index < FakeAction; end
      end

      module Settings
        class Show < FakeAction; end
      end
    end
  end

  # Not an action: Rokku cannot infer a policy from this name.
  module Services
    class Mailer < FakeAction; end
  end

  module Policies
    # Rokku 3 location (Zeitwerk-compatible).
    class TasksPolicy
      def initialize(roles)
        @user_roles = roles
        @authorized_roles_for_new = %w[level_one_user]
        @authorized_roles_for_destroy = %w[level_one_user]
        @authorized_roles_for_mark_done = %w[level_two_user]
        # @authorized_roles_for_edit is deliberately left unset (issue 2).
        # There is deliberately no archive? method (issue 3).
      end

      def new?
        (@authorized_roles_for_new & @user_roles).any?
      end

      def edit?
        (@authorized_roles_for_edit & @user_roles).any?
      end

      def destroy?
        (@authorized_roles_for_destroy & @user_roles).any?
      end

      def mark_done?
        (@authorized_roles_for_mark_done & @user_roles).any?
      end
    end

    # Nested resource, joined name: Actions::Admin::Users -> AdminUsersPolicy.
    class AdminUsersPolicy
      def initialize(roles)
        @user_roles = roles
      end

      def index?
        @user_roles.include?("admin")
      end
    end

    # Nested resource, nested module: Actions::Admin::Settings -> Policies::Admin::SettingsPolicy.
    module Admin
      class SettingsPolicy
        def initialize(roles)
          @user_roles = roles
        end

        def show?
          @user_roles.include?("admin")
        end
      end
    end
  end

  # No action name points here: only reachable with policy:.
  module Policies
    module Special
      class AuditPolicy
        def initialize(roles)
          @user_roles = roles
        end

        def index?
          @user_roles.include?("auditor")
        end

        def export?
          @user_roles.include?("auditor")
        end
      end
    end
  end

  # Rokku 2 location. Shadowed by Policies::TasksPolicy, so it must never be used.
  class TasksPolicy
    def initialize(_roles)
    end

    def new?
      raise "the Rokku 2 location must not win over Policies::"
    end
  end

  # Rokku 2 location only: still found through the fallback.
  class ReportsPolicy
    def initialize(roles)
      @user_roles = roles
    end

    def index?
      @user_roles.include?("viewer")
    end
  end
end

# A top-level policy must never be picked up for Testapp::Actions::Orphans.
class OrphansPolicy
  def initialize(_roles)
  end

  def index?
    true
  end
end

# A slice.
module Admin
  module Actions
    module Tasks
      class New < FakeAction; end
    end
  end

  module Policies
    class TasksPolicy
      def initialize(roles)
        @user_roles = roles
      end

      def new?
        @user_roles.include?("level_three_user")
      end
    end
  end
end
