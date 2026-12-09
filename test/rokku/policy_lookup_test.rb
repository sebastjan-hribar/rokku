# frozen_string_literal: true

require "test_helper"

# Fixes 3, 4 and 6: where Rokku looks for a policy,
# and what happens when none exists.
describe Rokku::PolicyLookup do
  def find(class_name)
    target = Rokku::Target.from_class_name(class_name)
    Rokku::PolicyLookup.find!(namespace: target.namespace, resource: target.resource, action_class_name: class_name)
  end

  describe ".candidates" do
    it "lists the Policies:: location first, then the Rokku 2 location" do
      _(Rokku::PolicyLookup.candidates(namespace: "Fsm", resource: ["Tasks"])).must_equal [
        "Fsm::Policies::TasksPolicy",
        "Fsm::TasksPolicy"
      ]
    end

    it "adds the nested-module form for nested resources" do
      _(Rokku::PolicyLookup.candidates(namespace: "Fsm", resource: %w[Admin Users])).must_equal [
        "Fsm::Policies::AdminUsersPolicy",
        "Fsm::Policies::Admin::UsersPolicy",
        "Fsm::AdminUsersPolicy"
      ]
    end
  end

  describe ".find!" do
    it "prefers <Ns>::Policies:: over the Rokku 2 location" do
      _(find("Testapp::Actions::Tasks::New")).must_equal Testapp::Policies::TasksPolicy
    end

    it "falls back to the Rokku 2 location" do
      _(find("Testapp::Actions::Reports::Index")).must_equal Testapp::ReportsPolicy
    end

    it "finds a nested resource by its joined name" do
      _(find("Testapp::Actions::Admin::Users::Index")).must_equal Testapp::Policies::AdminUsersPolicy
    end

    it "finds a nested resource in a nested module" do
      _(find("Testapp::Actions::Admin::Settings::Show")).must_equal Testapp::Policies::Admin::SettingsPolicy
    end

    it "finds a slice policy" do
      _(find("Admin::Actions::Tasks::New")).must_equal Admin::Policies::TasksPolicy
    end

    it "raises PolicyNotFound printing the action and every parsed name" do
      error = _ { find("Testapp::Actions::Projects::Index") }.must_raise Rokku::PolicyNotFound

      _(error.candidates).must_equal ["Testapp::Policies::ProjectsPolicy", "Testapp::ProjectsPolicy"]
      _(error.action_class_name).must_equal "Testapp::Actions::Projects::Index"
      _(error.message).must_include "Testapp::Policies::ProjectsPolicy"
      _(error.message).must_include "pass policy: for this action"
    end

    it "never picks up a top-level policy of the same name" do
      _(defined?(::OrphansPolicy)).must_equal "constant"
      _ { find("Testapp::Actions::Orphans::Index") }.must_raise Rokku::PolicyNotFound
    end
  end

  describe ".resolve with autoloaded constants" do
    it "loads a constant registered with autoload, as Zeitwerk does" do
      Dir.mktmpdir do |dir|
        path = File.join(dir, "lazy_policy.rb")
        File.write(path, <<~RUBY)
          module Autoapp
            module Policies
              class LazyPolicy; end
            end
          end
        RUBY
        Object.const_set(:Autoapp, Module.new)
        Autoapp.const_set(:Policies, Module.new)
        Autoapp::Policies.autoload(:LazyPolicy, path)

        _(Rokku::PolicyLookup.resolve("Autoapp::Policies::LazyPolicy")).must_equal Autoapp::Policies::LazyPolicy
      ensure
        Object.send(:remove_const, :Autoapp) if Object.const_defined?(:Autoapp, false)
      end
    end
  end
end
