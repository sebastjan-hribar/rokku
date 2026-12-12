# frozen_string_literal: true

require "test_helper"

# Fixes 3, 4 and 6: where Rokku looks for a policy (only <Ns>::Policies::),
# and what happens when none exists.
describe Rokku::PolicyLookup do
  # Test helper: reads the action name with Target, then calls
  # PolicyLookup.find!. Raises PolicyNotFound like find! does, hence the bang.
  def find_policy!(class_name)
    target = Rokku::Target.from_class_name(class_name)
    Rokku::PolicyLookup.find!(namespace: target.namespace, resource: target.resource, action_class_name: class_name)
  end

  describe ".policy_name" do
    it "puts the policy in <Ns>::Policies::" do
      _(Rokku::PolicyLookup.policy_name(namespace: "Fsm", resource: ["Tasks"])).must_equal "Fsm::Policies::TasksPolicy"
    end

    it "keeps a nested resource as modules (folder form)" do
      _(Rokku::PolicyLookup.policy_name(namespace: "Fsm", resource: %w[Admin Users])).must_equal "Fsm::Policies::Admin::UsersPolicy"
    end

    it "keeps a namespace of several segments" do
      _(Rokku::PolicyLookup.policy_name(namespace: "Fsm::Web", resource: ["Tasks"])).must_equal "Fsm::Web::Policies::TasksPolicy"
    end
  end

  describe ".find!" do
    it "finds a policy in <Ns>::Policies::" do
      _(find_policy!("Testapp::Actions::Tasks::New")).must_equal Testapp::Policies::TasksPolicy
    end

    it "does not look in the Rokku 2 location (<Ns>::<Res>Policy)" do
      _(defined?(Testapp::ReportsPolicy)).must_equal "constant"
      _ { find_policy!("Testapp::Actions::Reports::Index") }.must_raise Rokku::PolicyNotFound
    end

    it "finds a nested resource in its folder form" do
      _(find_policy!("Testapp::Actions::Admin::Users::Index")).must_equal Testapp::Policies::Admin::UsersPolicy
    end

    it "does not look for a flat name (Policies::AdminSettingsPolicy)" do
      _(defined?(Testapp::Policies::AdminSettingsPolicy)).must_equal "constant"
      error = _ { find_policy!("Testapp::Actions::Admin::Settings::Show") }.must_raise Rokku::PolicyNotFound

      _(error.policy_name).must_equal "Testapp::Policies::Admin::SettingsPolicy"
    end

    it "finds a slice policy" do
      _(find_policy!("Admin::Actions::Tasks::New")).must_equal Admin::Policies::TasksPolicy
    end

    it "raises PolicyNotFound naming the action and the policy it expected" do
      error = _ { find_policy!("Testapp::Actions::Projects::Index") }.must_raise Rokku::PolicyNotFound

      _(error.policy_name).must_equal "Testapp::Policies::ProjectsPolicy"
      _(error.action_class_name).must_equal "Testapp::Actions::Projects::Index"
      _(error.message).must_include "Testapp::Policies::ProjectsPolicy"
      _(error.message).must_include "pass policy: for this action"
    end

    it "never picks up a top-level policy of the same name" do
      _(defined?(::OrphansPolicy)).must_equal "constant"
      _ { find_policy!("Testapp::Actions::Orphans::Index") }.must_raise Rokku::PolicyNotFound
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
