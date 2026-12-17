# frozen_string_literal: true

require "test_helper"

# Hanami::Rokku#authorized? end to end. Facts about the request deny;
# anything that breaks the convention raises a Rokku::Error.
describe "Hanami::Rokku#authorized?" do
  let(:new_task) { Testapp::Actions::Tasks::New.new }

  describe "role check" do
    it "allows when one of the user's roles is listed" do
      _(new_task.authorized?(RolesUser.new(id: 1, roles: %w[guest_user level_one_user]))).must_equal true
    end

    it "denies a role that is not listed" do
      _(new_task.authorized?(RolesUser.new(id: 1, roles: ["guest_user"]))).must_equal false
    end

    it "denies a user with no roles" do
      _(new_task.authorized?(RolesUser.new(id: 1, roles: []))).must_equal false
    end

    it "takes no options: everything comes from the class name" do
      error = _ { new_task.authorized?(RolesUser.new(id: 1, roles: ["level_one_user"]), action: :destroy) }.must_raise ArgumentError

      _(error.message).must_include "unknown keyword: :action"
    end
  end

  describe "custom actions" do
    it "checks the allow line named after the action (MarkDone -> :mark_done)" do
      _(Testapp::Actions::Tasks::MarkDone.new.authorized?(RolesUser.new(id: 1, roles: ["level_two_user"]))).must_equal true
    end

    it "raises when the policy has no allow line for the action (Archive -> :archive)" do
      error = _ { Testapp::Actions::Tasks::Archive.new.authorized?(RolesUser.new(id: 1, roles: ["level_one_user"])) }.must_raise Rokku::Error

      _(error.message).must_include "Testapp::Policies::TasksPolicy has no allow line for :archive"
    end
  end

  describe "fix 1: signed-out user" do
    it "returns false for nil instead of raising" do
      _(new_task.authorized?(nil)).must_equal false
    end
  end

  describe "fix 2: an empty role list" do
    it "denies everyone" do
      edit_task = Testapp::Actions::Tasks::Edit.new

      _(edit_task.authorized?(RolesUser.new(id: 1, roles: ["level_one_user"]))).must_equal false
    end
  end

  describe "phase 2: only allow lines" do
    it "raises for a Rokku 2 policy with role lists" do
      error = _ { Testapp::Actions::Legacy::Index.new.authorized?(RolesUser.new(id: 1, roles: ["admin"])) }.must_raise Rokku::Error

      _(error.message).must_include "is not a Rokku 3 policy"
    end
  end

  describe "fix 3: missing policy" do
    it "raises PolicyNotFound when no policy class exists" do
      _ { Testapp::Actions::Projects::Index.new.authorized?(RolesUser.new(id: 1, roles: ["admin"])) }.must_raise Rokku::PolicyNotFound
    end
  end

  describe "fix 4: policies live in <Ns>::Policies::" do
    it "uses Testapp::Policies::TasksPolicy" do
      _(new_task.authorized?(RolesUser.new(id: 1, roles: ["level_one_user"]))).must_equal true
    end

    it "raises PolicyNotFound for a policy left in the Rokku 2 location" do
      _ { Testapp::Actions::Reports::Index.new.authorized?(RolesUser.new(id: 1, roles: ["viewer"])) }.must_raise Rokku::PolicyNotFound
    end
  end

  describe "fix 6: nested action namespaces" do
    let(:admin) { RolesUser.new(id: 1, roles: ["admin"]) }
    let(:viewer) { RolesUser.new(id: 2, roles: ["viewer"]) }

    it "checks Actions::Admin::Users::Index against Policies::Admin::UsersPolicy" do
      _(Testapp::Actions::Admin::Users::Index.new.authorized?(admin)).must_equal true
      _(Testapp::Actions::Admin::Users::Index.new.authorized?(viewer)).must_equal false
    end

    it "raises PolicyNotFound when only a flat-named policy exists" do
      _ { Testapp::Actions::Admin::Settings::Show.new.authorized?(admin) }.must_raise Rokku::PolicyNotFound
    end
  end

  describe "fix 7: roles array" do
    it "raises Rokku::Error for a user object without roles" do
      _ { new_task.authorized?(NoRolesUser.new(id: 1)) }.must_raise Rokku::Error
    end

    it "raises Rokku::Error when roles is not an array" do
      _ { new_task.authorized?(RolesUser.new(id: 1, roles: "level_one_user")) }.must_raise Rokku::Error
    end
  end

  describe "slices" do
    it "checks a slice action against the slice policy" do
      _(Admin::Actions::Tasks::New.new.authorized?(RolesUser.new(id: 1, roles: ["level_three_user"]))).must_equal true
    end
  end
end
