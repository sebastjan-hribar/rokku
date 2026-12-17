# frozen_string_literal: true

# Phase 4 stand-ins: a users policy with permit lines, as in Xpresstube and
# SEBA, and the four form actions.

module Testapp
  module Actions
    module Users
      # The helpers are private, as in a real action; the tests call them
      # through these methods, the way handle would.
      class FormAction < FakeAction
        def params_for(user, params)
          permitted_params(user, params: params)
        end

        def permissions_for(user)
          field_permissions(user)
        end
      end

      class New < FormAction; end

      class Create < FormAction; end

      class Edit < FormAction; end

      class Update < FormAction; end

      class Show < FormAction; end
    end
  end

  module Policies
    class UsersPolicy < Rokku::Policy
      allow :new, :create, :edit, :update, roles: %w[super_admin company_admin translator]
      allow :show, roles: %w[super_admin]

      permit :create, :update, fields: %i[name surname email], roles: %w[super_admin company_admin translator]
      permit :create, :update, fields: %i[roles active], roles: %w[super_admin company_admin]
      permit :create, :update, fields: %i[company_id], roles: %w[super_admin]

      permit_values :roles, roles: %w[super_admin], only: %w[super_admin company_admin company_pm translator]
      permit_values :roles, roles: %w[company_admin], only: %w[company_admin company_pm translator]
    end
  end
end
