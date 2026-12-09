# frozen_string_literal: true

require "test_helper"

# authorize! raises, so a base action can map errors once via handle_exception.
describe "Hanami::Rokku#authorize!" do
  let(:new_task) { Testapp::Actions::Tasks::New.new }

  it "returns true when allowed" do
    _(new_task.authorize!(RolesUser.new(id: 1, roles: ["level_one_user"]))).must_equal true
  end

  it "raises NotSignedIn for nil, so the app can redirect to sign-in" do
    _ { new_task.authorize!(nil) }.must_raise Rokku::NotSignedIn
  end

  it "raises NotAuthorized naming the policy method" do
    error = _ { new_task.authorize!(RolesUser.new(id: 1, roles: ["guest_user"])) }.must_raise Rokku::NotAuthorized

    _(error.message).must_equal "Not authorized: Testapp::Policies::TasksPolicy#new?"
    _(error.check.policy_class).must_equal Testapp::Policies::TasksPolicy
  end

  it "accepts the policy: escape hatch" do
    auditor = RolesUser.new(id: 1, roles: ["auditor"])
    policy = Testapp::Policies::Special::AuditPolicy

    _(new_task.authorize!(auditor, policy: policy, action: :index)).must_equal true
    _ { new_task.authorize!(RolesUser.new(id: 2, roles: ["guest"]), policy: policy, permission: :export?) }.must_raise Rokku::NotAuthorized
  end

  it "lets PolicyNotFound through: a missing policy is a setup error, not a 403" do
    _ { Testapp::Actions::Projects::Index.new.authorize!(RolesUser.new(id: 1, roles: ["admin"])) }.must_raise Rokku::PolicyNotFound
  end
end

describe "Rokku errors" do
  it "share Rokku::Error as parent" do
    [Rokku::NotSignedIn, Rokku::NotAuthorized, Rokku::PolicyNotFound, Rokku::TargetNotInferable].each do |error_class|
      _(error_class.ancestors).must_include Rokku::Error
    end
  end

  it "have default messages" do
    _(Rokku::NotSignedIn.new.message).must_equal "Not signed in"
    _(Rokku::NotAuthorized.new.message).must_equal "Not authorized"
  end
end
