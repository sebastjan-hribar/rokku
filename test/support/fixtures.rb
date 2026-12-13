# frozen_string_literal: true

# Plain Ruby stand-ins for Hanami users, actions and policies.
# No Hanami is loaded: Rokku must work from class names alone.

# House-convention user: a roles array.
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

    module Legacy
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

  module Policies
    # Rokku 3 location (Zeitwerk-compatible), Rokku 3 format.
    class TasksPolicy < Rokku::Policy
      allow :new, :destroy, roles: %w[level_one_user]
      allow :mark_done, roles: %w[level_two_user]
      # An empty list denies everyone.
      allow :edit, roles: %w[]
      # There is deliberately no allow line for :archive (a convention break).
    end

    # Nested resource, folder form: Actions::Admin::Users -> Policies::Admin::UsersPolicy
    # (app/policies/admin/users_policy.rb, mirroring app/actions/admin/users/).
    module Admin
      class UsersPolicy < Rokku::Policy
        allow :index, roles: %w[admin]
      end
    end

    # Flat name for Actions::Admin::Settings: Rokku 3 must NOT find it, because
    # only the folder form (Policies::Admin::SettingsPolicy) is looked for.
    class AdminSettingsPolicy < Rokku::Policy
      allow :show, roles: %w[admin]
    end

    # A Rokku 2 policy with role lists, in the right place: Rokku 3 raises.
    class LegacyPolicy
      def initialize(roles)
        @user_roles = roles
        @authorized_roles_for_index = %w[admin]
      end

      def index?
        (@authorized_roles_for_index & @user_roles).any?
      end
    end
  end

  # Left in the Rokku 2 location: Rokku 3 must NOT find it.
  class ReportsPolicy < Rokku::Policy
    allow :index, roles: %w[viewer]
  end
end

# A top-level policy must never be picked up for Testapp::Actions::Orphans.
class OrphansPolicy < Rokku::Policy
  allow :index, roles: %w[admin]
end

# A slice.
module Admin
  module Actions
    module Tasks
      class New < FakeAction; end
    end
  end

  module Policies
    class TasksPolicy < Rokku::Policy
      allow :new, roles: %w[level_three_user]
    end
  end
end
