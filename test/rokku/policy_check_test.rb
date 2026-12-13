# frozen_string_literal: true

require "test_helper"

# PolicyCheck: one check against its policy, true or false.
describe Rokku::PolicyCheck do
  def check_for(action, policy_class: Testapp::Policies::TasksPolicy)
    Rokku::Check.new(policy_class: policy_class, action: action, action_class_name: "Testapp::Actions::Tasks::Whatever")
  end

  it "allows when a role matches" do
    _(Rokku::PolicyCheck.call(check: check_for(:new), roles: ["level_one_user"])).must_equal true
  end

  it "denies when no role matches" do
    _(Rokku::PolicyCheck.call(check: check_for(:new), roles: ["guest_user"])).must_equal false
  end

  it "raises for a Rokku 2 policy with role lists" do
    check = check_for(:index, policy_class: Testapp::Policies::LegacyPolicy)
    error = _ { Rokku::PolicyCheck.call(check: check, roles: ["admin"]) }.must_raise Rokku::Error

    _(error.message).must_include "Testapp::Policies::LegacyPolicy is not a Rokku 3 policy"
    _(error.message).must_include "allow :index, roles: %w[admin]"
  end

  it "raises for a module found where a policy class should be" do
    _ { Rokku::PolicyCheck.call(check: check_for(:index, policy_class: Testapp::Policies), roles: []) }.must_raise Rokku::Error
  end

  it "lets the policy's own error through when the action has no allow line" do
    error = _ { Rokku::PolicyCheck.call(check: check_for(:archive), roles: ["level_one_user"]) }.must_raise Rokku::Error

    _(error.message).must_include "no allow line for :archive"
  end
end
