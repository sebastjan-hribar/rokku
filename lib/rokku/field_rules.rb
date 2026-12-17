# frozen_string_literal: true

module Rokku
  # One action from one permit line: which fields these roles may set.
  #
  #   permit :create, :update, fields: %i[name email], roles: %w[company_admin]
  #   # -> FieldRule(action: :create, fields: [:name, :email], roles: ["company_admin"])
  #   #    FieldRule(action: :update, fields: [:name, :email], roles: ["company_admin"])
  FieldRule = Data.define(:action, :fields, :roles) do
    def for_roles?(user_roles)
      (roles & user_roles).any?
    end
  end

  # One permit_values line: which values these roles may give one field.
  #
  #   permit_values :roles, roles: %w[company_admin], only: %w[company_admin translator]
  #   # -> ValueRule(field: :roles, roles: ["company_admin"], values: ["company_admin", "translator"])
  ValueRule = Data.define(:field, :roles, :values) do
    def for_roles?(user_roles)
      (roles & user_roles).any?
    end
  end

  # What the form for one action may show, handed to the view:
  #
  #   # action (Edit)
  #   response.render(view, permissions: field_permissions(current_user))
  #   # view
  #   <% if permissions.field?(:company_id) %> … select … <% end %>
  #   <% user_roles.select { |_label, value| permissions.value?(:roles, value) } %>
  #
  # fields: the fields this user may set
  # values: field => allowed values, only for fields with permit_values lines
  FieldPermissions = Data.define(:fields, :values) do
    # May the user set this field at all?
    def field?(field)
      fields.include?(field)
    end

    # May the user give this field this value? A field the user may not set
    # allows no value. A field without permit_values lines allows any value.
    def value?(field, value)
      return false unless field?(field)
      return true unless values.key?(field)

      values[field].include?(value)
    end
  end
end
