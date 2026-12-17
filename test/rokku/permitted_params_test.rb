# frozen_string_literal: true

require "test_helper"

# End to end, as an action calls them: permitted_params and field_permissions.
describe "Hanami::Rokku fields" do
  let(:company_admin) { RolesUser.new(id: 2, roles: ["company_admin"]) }
  let(:translator) { RolesUser.new(id: 3, roles: ["translator"]) }
  let(:update) { Testapp::Actions::Users::Update.new }

  describe "permitted_params" do
    it "returns the params unchanged when all is allowed" do
      _(update.params_for(company_admin, {name: "Ana", roles: ["translator"]})).must_equal({name: "Ana", roles: ["translator"]})
    end

    it "raises Rokku::Error for string keys: those are unvalidated params" do
      error = _ { update.params_for(company_admin, {"name" => "Ana"}) }.must_raise Rokku::Error

      _(error.message).must_include "symbol keys"
    end

    it "raises NotAuthorized for a field the role may not set" do
      error = _ { update.params_for(translator, {name: "Ana", roles: ["super_admin"]}) }.must_raise Rokku::NotAuthorized

      _(error.message).must_equal "Not authorized: Testapp::Policies::UsersPolicy (allow :update): field roles"
    end

    it "raises NotAuthorized for a value the role may not give" do
      error = _ { update.params_for(company_admin, {roles: ["super_admin"]}) }.must_raise Rokku::NotAuthorized

      _(error.detail).must_equal 'value "super_admin" for roles'
    end

    it "raises NotSignedIn for nil" do
      _ { update.params_for(nil, {name: "Ana"}) }.must_raise Rokku::NotSignedIn
    end

    it "raises Rokku::Error for params that aren't a hash" do
      _ { update.params_for(company_admin, nil) }.must_raise Rokku::Error
    end

    it "uses the action's own permit lines" do
      show = Testapp::Actions::Users::Show.new

      _ { show.params_for(company_admin, {name: "Ana"}) }.must_raise Rokku::NotAuthorized
    end
  end

  describe "field_permissions" do
    it "gives the edit form the update permissions" do
      permissions = Testapp::Actions::Users::Edit.new.permissions_for(company_admin)

      _(permissions.field?(:roles)).must_equal true
      _(permissions.field?(:company_id)).must_equal false
      _(permissions.value?(:roles, "translator")).must_equal true
      _(permissions.value?(:roles, "super_admin")).must_equal false
    end

    it "gives the new form the create permissions" do
      permissions = Testapp::Actions::Users::New.new.permissions_for(translator)

      _(permissions.fields).must_equal %i[name surname email]
    end

    it "allows any value for a field without permit_values, none for a field the user can't set" do
      permissions = Testapp::Actions::Users::Edit.new.permissions_for(translator)

      _(permissions.value?(:email, "a@b.si")).must_equal true
      _(permissions.value?(:roles, "translator")).must_equal false
    end
  end
end
