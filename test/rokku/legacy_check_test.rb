# frozen_string_literal: true

require "test_helper"

# Fixes 2 and 3, tested on Rokku::LegacyCheck directly, so step 4 can go
# green before authorized? (step 5) exists.
describe Rokku::LegacyCheck do
  def check_for(permission, policy_class: Testapp::Policies::TasksPolicy)
    Rokku::Check.new(policy_class: policy_class, permission: permission, action_class_name: "Testapp::Actions::Tasks::Whatever")
  end

  describe "a REST permission" do
    it "allows when a role matches" do
      _(Rokku::LegacyCheck.call(check: check_for(:new?), roles: ["level_one_user"])).must_equal true
    end

    it "denies when no role matches" do
      _(Rokku::LegacyCheck.call(check: check_for(:new?), roles: ["guest_user"])).must_equal false
    end

    it "returns exactly true or false, whatever the policy returns" do
      truthy_policy = Class.new do
        def initialize(_roles)
        end

        def show?
          "yes"
        end
      end

      _(Rokku::LegacyCheck.call(check: check_for(:show?, policy_class: truthy_policy), roles: [])).must_equal true
    end
  end

  describe "fix 3: nothing to call" do
    it "denies and warns when there is no permission (custom action without permission:)" do
      result = nil

      _ { result = Rokku::LegacyCheck.call(check: check_for(nil), roles: ["level_one_user"]) }.must_output nil, /not a REST action.*permission:/
      _(result).must_equal false
    end

    it "denies and warns when the policy has no such method" do
      result = nil

      _ { result = Rokku::LegacyCheck.call(check: check_for(:archive?), roles: ["level_one_user"]) }.must_output nil, /TasksPolicy has no archive\? method/
      _(result).must_equal false
    end
  end

  describe "fix 2: role list left commented out" do
    it "denies and warns instead of raising" do
      result = nil

      _ { result = Rokku::LegacyCheck.call(check: check_for(:edit?), roles: ["level_one_user"]) }.must_output nil, /the role list is not set/
      _(result).must_equal false
    end

    it "re-raises any other NoMethodError from inside a policy" do
      broken = Class.new do
        def initialize(_roles)
        end

        def show?
          nil.upcase
        end
      end

      _ { Rokku::LegacyCheck.call(check: check_for(:show?, policy_class: broken), roles: []) }.must_raise NoMethodError
    end
  end

  describe ".commented_out_role_list?" do
    it "recognises the error that (nil & roles).any? raises" do
      error = _ { (nil & ["admin"]).any? }.must_raise NoMethodError

      _(Rokku::LegacyCheck.commented_out_role_list?(error)).must_equal true
    end

    it "ignores other NoMethodErrors" do
      error = _ { nil.upcase }.must_raise NoMethodError

      _(Rokku::LegacyCheck.commented_out_role_list?(error)).must_equal false
    end
  end
end
