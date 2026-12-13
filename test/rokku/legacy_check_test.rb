# frozen_string_literal: true

require "test_helper"

# Fixes 2 and 3, tested on Rokku::LegacyCheck directly.
describe Rokku::LegacyCheck do
  def check_for(permission, policy_class: Testapp::Policies::TasksPolicy)
    Rokku::Check.new(policy_class: policy_class, permission: permission, action_class_name: "Testapp::Actions::Tasks::Whatever")
  end

  describe "calling the policy method" do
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

  describe "fix 3: the policy doesn't define the method" do
    it "raises Rokku::Error saying which method to add" do
      error = _ { Rokku::LegacyCheck.call(check: check_for(:archive?), roles: ["level_one_user"]) }.must_raise Rokku::Error

      _(error.message).must_include "Testapp::Policies::TasksPolicy must define archive?"
    end
  end

  describe "fix 2: role list left commented out" do
    it "raises Rokku::Error instead of a cryptic NoMethodError" do
      error = _ { Rokku::LegacyCheck.call(check: check_for(:edit?), roles: ["level_one_user"]) }.must_raise Rokku::Error

      _(error.message).must_include "the role list is not set"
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
