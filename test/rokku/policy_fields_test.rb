# frozen_string_literal: true

require "test_helper"

# Phase 4 on Rokku::Policy: permit, permit_values and the field checks.
# The policy is Testapp::Policies::UsersPolicy (test/support/field_fixtures.rb).
describe "Rokku::Policy fields" do
  let(:policy) { Testapp::Policies::UsersPolicy }

  describe ".permit and .permit_values" do
    it "store one field rule per action, frozen" do
      rule = policy.field_rules.find { |line| line.action == :update && line.fields == [:company_id] }

      _(rule.roles).must_equal ["super_admin"]
      _(policy.field_rules).must_be :frozen?
    end

    it "raise for fields that aren't a list of symbols" do
      _ { Class.new(Rokku::Policy).permit(:update, fields: %w[name], roles: %w[admin]) }.must_raise Rokku::Error
      _ { Class.new(Rokku::Policy).permit(:update, fields: [], roles: %w[admin]) }.must_raise Rokku::Error
    end

    it "raise without an action" do
      error = _ { Class.new(Rokku::Policy).permit(fields: %i[name], roles: %w[admin]) }.must_raise Rokku::Error

      _(error.message).must_include "Permit needs at least one action"
    end

    it "raise after the policy was used, like allow" do
      late = Class.new(Rokku::Policy)
      late.rules

      _ { late.permit(:update, fields: %i[name], roles: %w[admin]) }.must_raise Rokku::Error
      _ { late.permit_values(:roles, roles: %w[admin], only: %w[a]) }.must_raise Rokku::Error
    end

    it "raise for permit_values without a list of values" do
      _ { Class.new(Rokku::Policy).permit_values(:roles, roles: %w[admin], only: []) }.must_raise Rokku::Error
      _ { Class.new(Rokku::Policy).permit_values("roles", roles: %w[admin], only: %w[a]) }.must_raise Rokku::Error
    end
  end

  describe ".permitted_fields" do
    it "joins the lines for the user's roles, each field once" do
      _(policy.permitted_fields(action: :update, roles: %w[company_admin translator])).must_equal %i[name surname email roles active]
    end

    it "is empty for a role without permit lines" do
      _(policy.permitted_fields(action: :update, roles: %w[guest])).must_equal []
    end
  end

  describe ".permitted_values" do
    it "lists the values the roles may give" do
      _(policy.permitted_values(field: :roles, roles: %w[company_admin])).must_equal %w[company_admin company_pm translator]
    end

    it "is nil for a field without permit_values lines (any value)" do
      _(policy.permitted_values(field: :email, roles: %w[company_admin])).must_be_nil
    end

    it "is empty for a role without a line, once the field has lines" do
      _(policy.permitted_values(field: :roles, roles: %w[translator])).must_equal []
    end
  end

  describe ".fields_for and .values_for (printing the permit lines)" do
    it "lists the fields a role may set per action" do
      _(policy.fields_for("translator")).must_equal({create: %i[name surname email], update: %i[name surname email]})
    end

    it "lists the values a role may give" do
      _(policy.values_for("company_admin")).must_equal({roles: %w[company_admin company_pm translator]})
      _(policy.values_for("translator")).must_equal({})
    end
  end

  describe ".params_problem" do
    it "is nil when every field and value is allowed" do
      params = {name: "Ana", roles: %w[translator company_pm]}

      _(policy.params_problem(action: :update, roles: %w[company_admin], params: params)).must_be_nil
    end

    it "names a field the role may not set" do
      params = {name: "Ana", company_id: 9}

      _(policy.params_problem(action: :update, roles: %w[company_admin], params: params)).must_equal "field company_id"
    end

    it "names a value the role may not give, in a list or alone" do
      _(policy.params_problem(action: :update, roles: %w[company_admin], params: {roles: %w[translator super_admin]})).must_equal 'value "super_admin" for roles'
      _(policy.params_problem(action: :update, roles: %w[company_admin], params: {roles: "super_admin"})).must_equal 'value "super_admin" for roles'
    end
  end
end
