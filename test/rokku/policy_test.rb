# frozen_string_literal: true

require "test_helper"

# Policies used only by these tests, named so error messages can be checked.
module PolicyExamples
  class TasksPolicy < Rokku::Policy
    allow :index, :show, roles: %w[admin]
    allow :destroy, roles: %w[]
  end

  class ProjectsPolicy < Rokku::Policy
    allow :show, roles: %w[viewer]
  end

  class SplitPolicy < Rokku::Policy
    allow :show, roles: %w[admin]
    allow :show, roles: %w[technician]
  end

  class WorkOrdersPolicy < Rokku::Policy
    allow :index, :show, roles: %w[admin technician]
    allow :destroy, roles: %w[admin]
    allow :mark_done, roles: %w[technician]
    allow :archive, roles: %w[]
  end

  # Only the "used, then allow" test touches this one.
  class LatePolicy < Rokku::Policy
    allow :index, roles: %w[admin]
  end
end

# The allow DSL on Rokku::Policy.
describe Rokku::Policy do
  describe ".allow" do
    it "adds one rule per action, with an empty role list allowed" do
      _(PolicyExamples::TasksPolicy.rules).must_equal [
        Rokku::Rule.new(action: :index, roles: ["admin"]),
        Rokku::Rule.new(action: :show, roles: ["admin"]),
        Rokku::Rule.new(action: :destroy, roles: [])
      ]
    end

    it "keeps each policy's rules separate" do
      _(PolicyExamples::ProjectsPolicy.rules.map(&:action)).must_equal [:show]
    end

    # The tests below call allow on a fresh, unnamed policy class: these
    # mistakes would stop a real policy file from loading.
    it "requires roles:" do
      _ { Class.new(Rokku::Policy).allow(:index) }.must_raise ArgumentError
    end

    it "raises without an action" do
      error = _ { Class.new(Rokku::Policy).allow(roles: %w[admin]) }.must_raise Rokku::Error

      _(error.message).must_include "Allow needs at least one action"
    end

    it "raises for an action that isn't a symbol" do
      error = _ { Class.new(Rokku::Policy).allow("index", roles: %w[admin]) }.must_raise Rokku::Error

      _(error.message).must_include "Actions are symbols"
    end

    it "raises for roles that aren't a list of strings" do
      _ { Class.new(Rokku::Policy).allow(:index, roles: "admin") }.must_raise Rokku::Error
      _ { Class.new(Rokku::Policy).allow(:index, roles: [:admin]) }.must_raise Rokku::Error
    end

    it "raises when an allow line runs after the policy was used" do
      PolicyExamples::LatePolicy.rules

      error = _ { PolicyExamples::LatePolicy.allow(:show, roles: %w[admin]) }.must_raise Rokku::Error
      _(error.message).must_include "PolicyExamples::LatePolicy: the rules were fixed"
    end
  end

  describe ".rules" do
    it "is frozen, so nothing can change it while requests are checked" do
      _(PolicyExamples::TasksPolicy.rules).must_be :frozen?
      _(PolicyExamples::TasksPolicy.rules.first.roles).must_be :frozen?
    end
  end

  describe ".allows?" do
    let(:work_orders) { PolicyExamples::WorkOrdersPolicy }

    it "allows when one of the roles is listed" do
      _(work_orders.allows?(action: :index, roles: %w[guest technician])).must_equal true
    end

    it "denies when none of the roles is listed" do
      _(work_orders.allows?(action: :destroy, roles: %w[technician])).must_equal false
    end

    it "denies everyone for an empty role list" do
      _(work_orders.allows?(action: :archive, roles: %w[admin])).must_equal false
    end

    it "denies a user with no roles" do
      _(work_orders.allows?(action: :index, roles: [])).must_equal false
    end

    it "allows when any of several lines for the action matches (OR)" do
      _(PolicyExamples::SplitPolicy.allows?(action: :show, roles: %w[technician])).must_equal true
    end

    it "raises when the policy has no allow line for the action" do
      error = _ { work_orders.allows?(action: :edit, roles: %w[admin]) }.must_raise Rokku::Error

      _(error.message).must_include "PolicyExamples::WorkOrdersPolicy has no allow line for :edit"
      _(error.message).must_include "an empty list denies everyone"
    end
  end

  describe ".rules_for" do
    let(:work_orders) { PolicyExamples::WorkOrdersPolicy }

    it "lists the actions a role may run, with their conditions (none yet)" do
      _(work_orders.rules_for("technician")).must_equal({index: [[]], show: [[]], mark_done: [[]]})
      _(work_orders.rules_for("admin")).must_equal({index: [[]], show: [[]], destroy: [[]]})
    end

    it "is empty for a role with no rules" do
      _(work_orders.rules_for("guest")).must_equal({})
    end
  end
end
