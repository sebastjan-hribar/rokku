# frozen_string_literal: true

require "test_helper"

# Phase 3 on Rokku::Policy: if:, the record check and the list filter.
# The policy is Testapp::Policies::WorkOrdersPolicy (test/support/record_fixtures.rb).
describe "Rokku::Policy with records" do
  let(:policy) { Testapp::Policies::WorkOrdersPolicy }
  let(:technician) { StaffUser.new(id: 7, roles: ["technician"], company_id: 3, project_ids: []) }
  let(:own_open) { WorkOrder.new(id: 1, company_id: 3, technician_id: 7, project_id: 10, status: "open") }
  let(:own_done) { WorkOrder.new(id: 2, company_id: 3, technician_id: 7, project_id: 10, status: "done") }
  let(:colleagues) { WorkOrder.new(id: 3, company_id: 3, technician_id: 8, project_id: 10, status: "in_progress") }

  describe "rule types in the class body" do
    it "raises for a column that isn't a symbol" do
      error = _ { Class.new(Rokku::Policy) { owner("technician_id") } }.must_raise Rokku::Error

      _(error.message).must_include "a rule's column is a symbol"
    end

    it "raises for within on a column that doesn't end in _id" do
      error = _ { Class.new(Rokku::Policy) { within(:projects) } }.must_raise Rokku::Error

      _(error.message).must_include "within reads user.<name>_ids"
    end

    it "raises for state without a list of values" do
      _ { Class.new(Rokku::Policy) { state(:status, "open") } }.must_raise Rokku::Error
      _ { Class.new(Rokku::Policy) { state(:status, []) } }.must_raise Rokku::Error
    end
  end

  describe ".allow with if:" do
    it "stores one condition as a list of one" do
      rule = policy.rules.find { |line| line.action == :show && line.roles.include?("technician") }

      _(rule.conditions.map(&:inspect)).must_equal ["owner(:technician_id)"]
    end

    it "stores a list of conditions, frozen" do
      rule = policy.rules.find { |line| line.action == :update && line.roles.include?("technician") }

      _(rule.conditions.map(&:inspect)).must_equal ["owner(:technician_id)", 'state(:status, ["open", "in_progress"])']
      _(rule.conditions).must_be :frozen?
    end

    it "raises for an option other than roles: and if:" do
      error = _ { Class.new(Rokku::Policy).allow(:index, roles: %w[admin], iff: nil) }.must_raise Rokku::Error

      _(error.message).must_include "allow takes roles: and if:"
    end

    it "raises for something after if: that isn't a rule type" do
      error = _ { Class.new(Rokku::Policy).allow(:index, roles: %w[admin], if: :owner?) }.must_raise Rokku::Error

      _(error.message).must_include "if: takes owner(:column)"
    end
  end

  describe ".allows? (the role check)" do
    it "passes on a conditional line without looking at a record" do
      _(policy.allows?(action: :update, roles: ["technician"])).must_equal true
    end
  end

  describe ".allows_record?" do
    it "allows when the role matches and every condition holds" do
      _(policy.allows_record?(action: :update, user: technician, roles: technician.roles, record: own_open)).must_equal true
    end

    it "denies when one condition fails (AND)" do
      _(policy.allows_record?(action: :update, user: technician, roles: technician.roles, record: own_done)).must_equal false
      _(policy.allows_record?(action: :update, user: technician, roles: technician.roles, record: colleagues)).must_equal false
    end

    it "allows an unconditional line for any record" do
      admin = StaffUser.new(id: 1, roles: ["admin"], company_id: nil, project_ids: [])

      _(policy.allows_record?(action: :destroy, user: admin, roles: admin.roles, record: colleagues)).must_equal true
    end

    it "allows through within" do
      manager = StaffUser.new(id: 5, roles: ["project_manager"], company_id: 3, project_ids: [10])

      _(policy.allows_record?(action: :update, user: manager, roles: manager.roles, record: colleagues)).must_equal true
    end

    it "denies a role without a line, whatever the record" do
      _(policy.allows_record?(action: :destroy, user: technician, roles: technician.roles, record: own_open)).must_equal false
    end

    it "raises when the policy has no line for the action" do
      _ { policy.allows_record?(action: :archive, user: technician, roles: technician.roles, record: own_open) }.must_raise Rokku::Error
    end
  end

  describe ".index_filter" do
    def query_for(user)
      policy.index_filter(user: user, roles: user.roles).call(FakeRelation.new).query
    end

    it "ORs a role's lines with union and ANDs a line's conditions" do
      _(query_for(technician)).must_equal(
        '(work_orders WHERE technician_id = 7) UNION (work_orders WHERE company_id = 3 WHERE status = ["open"])'
      )
    end

    it "filters on one line" do
      viewer = StaffUser.new(id: 4, roles: ["viewer"], company_id: 3, project_ids: [])

      _(query_for(viewer)).must_equal "work_orders WHERE company_id = 3"
    end

    it "leaves the relation unchanged for an unconditional line" do
      admin = StaffUser.new(id: 1, roles: ["admin", "viewer"], company_id: 3, project_ids: [])

      _(query_for(admin)).must_equal "work_orders"
    end

    it "returns no rows for a role without an index line" do
      guest = StaffUser.new(id: 2, roles: ["guest"], company_id: 3, project_ids: [])

      _(query_for(guest)).must_equal "work_orders WHERE false"
    end

    it "reads the user's values when it is built, so a missing one raises early" do
      no_list = Data.define(:id, :roles).new(id: 5, roles: ["project_manager"])

      _ { policy.index_filter(user: no_list, roles: no_list.roles) }.must_raise Rokku::Error
    end
  end

  describe ".rules_for" do
    it "lists one group of conditions per line" do
      _(policy.rules_for("technician").transform_values { |groups| groups.map { |group| group.map(&:inspect) } }).must_equal(
        index: [["owner(:technician_id)"], ["same(:company_id)", 'state(:status, ["open"])']],
        show: [["owner(:technician_id)"]],
        update: [["owner(:technician_id)", 'state(:status, ["open", "in_progress"])']]
      )
    end
  end
end
