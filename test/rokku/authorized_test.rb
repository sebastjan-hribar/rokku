# frozen_string_literal: true

require "test_helper"

# Hanami::Rokku#authorized? end to end: the standard pattern (policy read from
# the action's class name), the policy: escape hatch, then one describe per fix.
describe "Hanami::Rokku#authorized?" do
  let(:new_task) { Testapp::Actions::Tasks::New.new }
  let(:auditor) { RolesUser.new(id: 1, roles: ["auditor"]) }

  describe "standard pattern: policy read from the class name" do
    it "allows a role given as a string" do
      _(new_task.authorized?(RolesUser.new(id: 1, roles: "level_one_user"))).must_equal true
    end

    it "allows when one of several roles matches" do
      _(new_task.authorized?(RolesUser.new(id: 1, roles: %w[guest_user level_one_user]))).must_equal true
    end

    it "denies a role that is not listed" do
      _(new_task.authorized?(RolesUser.new(id: 1, roles: "guest_user"))).must_equal false
    end

    it "denies a user with no roles" do
      _(new_task.authorized?(RolesUser.new(id: 1, roles: []))).must_equal false
    end

    it "denies a custom action without permission: and says how to fix it" do
      archive = Testapp::Actions::Tasks::Archive.new
      result = nil

      _ { result = archive.authorized?(RolesUser.new(id: 1, roles: "level_one_user")) }.must_output nil, /not a REST action.*permission:/
      _(result).must_equal false
    end

    it "uses permission: for a custom action on the policy read from the class name" do
      mark_done = Testapp::Actions::Tasks::MarkDone.new

      _(mark_done.authorized?(RolesUser.new(id: 1, roles: "level_two_user"), permission: :mark_done?)).must_equal true
    end
  end

  describe "escape hatch: policy:" do
    it "uses the given policy class, without reading the class name" do
      action = Testapp::Actions::Projects::Index.new # no ProjectsPolicy exists

      _(action.authorized?(auditor, policy: Testapp::Policies::Special::AuditPolicy, action: :index)).must_equal true
    end

    it "works from a class that is not named like an action" do
      mailer = Testapp::Services::Mailer.new

      _(mailer.authorized?(auditor, policy: Testapp::Policies::Special::AuditPolicy, action: :index)).must_equal true
    end

    it "takes the action from the class name when only policy: is given" do
      action = Testapp::Actions::Projects::Index.new

      _(action.authorized?(auditor, policy: Testapp::Policies::Special::AuditPolicy)).must_equal true
    end

    it "calls a custom policy method named with permission:" do
      mailer = Testapp::Services::Mailer.new

      _(mailer.authorized?(auditor, policy: Testapp::Policies::Special::AuditPolicy, permission: :export?)).must_equal true
    end

    it "rejects a policy: that is not a class" do
      _ { new_task.authorized?(auditor, policy: "Testapp::Policies::TasksPolicy") }.must_raise ArgumentError
    end
  end

  describe "fix 1: signed-out user" do
    it "returns false for nil instead of raising" do
      _(new_task.authorized?(nil)).must_equal false
    end

    it "returns false for nil with an explicit policy too" do
      _(new_task.authorized?(nil, policy: Testapp::Policies::TasksPolicy, action: :new)).must_equal false
    end
  end

  describe "fix 2: role list left commented out" do
    it "denies and warns instead of raising" do
      edit_task = Testapp::Actions::Tasks::Edit.new
      result = nil

      _ { result = edit_task.authorized?(RolesUser.new(id: 1, roles: "level_one_user")) }.must_output nil, /TasksPolicy#edit\?: the role list is not set/
      _(result).must_equal false
    end
  end

  describe "fix 3: missing policy or policy method" do
    let(:user) { RolesUser.new(id: 1, roles: "level_one_user") }

    it "denies and warns when the policy has no such method" do
      result = nil

      _ { result = new_task.authorized?(user, permission: :archive?) }.must_output nil, /TasksPolicy has no archive\? method/
      _(result).must_equal false
    end

    it "stays silent in production" do
      with_env("HANAMI_ENV" => "production") do
        _ { _(new_task.authorized?(user, permission: :archive?)).must_equal false }.must_be_silent
      end
    end

    it "raises PolicyNotFound when no policy class exists" do
      _ { Testapp::Actions::Projects::Index.new.authorized?(user) }.must_raise Rokku::PolicyNotFound
    end
  end

  describe "fix 4: policies live in <Ns>::Policies::" do
    it "uses Testapp::Policies::TasksPolicy" do
      _(new_task.authorized?(RolesUser.new(id: 1, roles: "level_one_user"))).must_equal true
    end

    it "raises PolicyNotFound for a policy left in the Rokku 2 location" do
      _ { Testapp::Actions::Reports::Index.new.authorized?(RolesUser.new(id: 1, roles: ["viewer"])) }.must_raise Rokku::PolicyNotFound
    end
  end

  describe "fix 6: nested action namespaces" do
    let(:admin) { RolesUser.new(id: 1, roles: "admin") }
    let(:viewer) { RolesUser.new(id: 2, roles: "viewer") }

    it "checks Actions::Admin::Users::Index against Policies::Admin::UsersPolicy#index?" do
      _(Testapp::Actions::Admin::Users::Index.new.authorized?(admin)).must_equal true
      _(Testapp::Actions::Admin::Users::Index.new.authorized?(viewer)).must_equal false
    end

    it "raises PolicyNotFound when only a flat-named policy exists" do
      _ { Testapp::Actions::Admin::Settings::Show.new.authorized?(admin) }.must_raise Rokku::PolicyNotFound
    end
  end

  describe "fix 7: roles array" do
    it "authorizes a user holding several roles when one matches" do
      _(new_task.authorized?(RolesUser.new(id: 1, roles: %w[viewer level_one_user]))).must_equal true
    end

    it "raises Rokku::Error for a user object without roles" do
      _ { new_task.authorized?(NoRolesUser.new(id: 1)) }.must_raise Rokku::Error
    end
  end

  describe "slices and Rokku 2 manual mode" do
    it "checks a slice action against the slice policy" do
      _(Admin::Actions::Tasks::New.new.authorized?(RolesUser.new(id: 1, roles: "level_three_user"))).must_equal true
    end

    it "checks another namespace when given namespace:, resource: and action:" do
      user = RolesUser.new(id: 1, roles: "level_three_user")

      _(new_task.authorized?(user, namespace: "Admin", resource: "Tasks", action: "New")).must_equal true
      _(new_task.authorized?(user)).must_equal false
    end

    it "checks another action of the same resource when given only action:" do
      _(new_task.authorized?(RolesUser.new(id: 1, roles: "level_one_user"), action: "destroy")).must_equal true
    end
  end
end
