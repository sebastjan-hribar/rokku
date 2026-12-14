# frozen_string_literal: true

require "test_helper"

# The four rule types: one record (matches?) and a list (filter).
describe Rokku::Conditions do
  let(:user) { StaffUser.new(id: 7, roles: ["technician"], company_id: 3, project_ids: [10, 11]) }
  let(:record) { WorkOrder.new(id: 1, company_id: 3, technician_id: 7, project_id: 10, status: "open") }
  let(:other) { WorkOrder.new(id: 2, company_id: 4, technician_id: 8, project_id: 12, status: "done") }

  describe "owner" do
    let(:condition) { Rokku::Conditions::Owner.new(column: :technician_id) }

    it "matches a record whose column holds the user's id" do
      _(condition.matches?(user: user, record: record)).must_equal true
      _(condition.matches?(user: user, record: other)).must_equal false
    end

    it "filters on the user's id" do
      _(condition.filter(user: user)).must_equal({technician_id: 7})
    end

    it "reads like the line in the policy" do
      _(condition.inspect).must_equal "owner(:technician_id)"
    end
  end

  describe "same" do
    let(:condition) { Rokku::Conditions::Same.new(column: :company_id) }

    it "matches a record that shares the user's value" do
      _(condition.matches?(user: user, record: record)).must_equal true
      _(condition.matches?(user: user, record: other)).must_equal false
    end

    it "filters on the user's value" do
      _(condition.filter(user: user)).must_equal({company_id: 3})
    end

    it "never matches when the user's value is nil, not even a record with nil" do
      no_company = StaffUser.new(id: 9, roles: [], company_id: nil, project_ids: [])
      orphan = WorkOrder.new(id: 3, company_id: nil, technician_id: 8, project_id: nil, status: "open")

      _(condition.matches?(user: no_company, record: orphan)).must_equal false
      _(condition.filter(user: no_company)).must_equal({company_id: []})
    end
  end

  describe "within" do
    let(:condition) { Rokku::Conditions::Within.new(column: :project_id) }

    it "matches a record whose value is in the user's _ids list" do
      _(condition.matches?(user: user, record: record)).must_equal true
      _(condition.matches?(user: user, record: other)).must_equal false
    end

    it "filters on the user's list" do
      _(condition.filter(user: user)).must_equal({project_id: [10, 11]})
    end

    it "raises when the user's list isn't an array" do
      no_list = StaffUser.new(id: 9, roles: [], company_id: 3, project_ids: nil)

      error = _ { condition.matches?(user: no_list, record: record) }.must_raise Rokku::Error
      _(error.message).must_include "user.project_ids must be an array"
    end
  end

  describe "state" do
    let(:condition) { Rokku::Conditions::State.new(column: :status, values: %w[open in_progress]) }

    it "matches a record whose value is one of the listed ones" do
      _(condition.matches?(user: user, record: record)).must_equal true
      _(condition.matches?(user: user, record: other)).must_equal false
    end

    it "filters on the listed values" do
      _(condition.filter(user: user)).must_equal({status: %w[open in_progress]})
    end

    it "reads like the line in the policy" do
      _(condition.inspect).must_equal 'state(:status, ["open", "in_progress"])'
    end
  end

  it "raises when the record lacks the column, since rules never query the database" do
    condition = Rokku::Conditions::Owner.new(column: :driver_id)

    error = _ { condition.matches?(user: user, record: record) }.must_raise Rokku::Error
    _(error.message).must_include "The record (WorkOrder) has no driver_id"
  end
end
