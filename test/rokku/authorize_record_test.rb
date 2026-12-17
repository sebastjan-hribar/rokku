# frozen_string_literal: true

require "test_helper"

# End to end, as an action calls them: authorized?/authorize! with a record,
# and index_scope. Actions are Testapp::Actions::WorkOrders::* (record_fixtures.rb).
describe "Hanami::Rokku with records" do
  let(:technician) { StaffUser.new(id: 7, roles: ["technician"], company_id: 3, project_ids: []) }
  let(:own_open) { WorkOrder.new(id: 1, company_id: 3, technician_id: 7, project_id: 10, status: "open") }
  let(:colleagues) { WorkOrder.new(id: 3, company_id: 3, technician_id: 8, project_id: 10, status: "open") }
  let(:update) { Testapp::Actions::WorkOrders::Update.new }

  describe "without a record: the role check (the before hook)" do
    it "passes a role whose only line is conditional" do
      _(update.authorized?(technician)).must_equal true
      _(update.authorize!(technician)).must_equal true
    end
  end

  describe "with a record" do
    it "allows a record the conditions accept" do
      _(update.authorized?(technician, record: own_open)).must_equal true
      _(update.authorize!(technician, record: own_open)).must_equal true
    end

    it "denies a record the conditions reject" do
      _(update.authorized?(technician, record: colleagues)).must_equal false

      error = _ { update.authorize!(technician, record: colleagues) }.must_raise Rokku::NotAuthorized
      _(error.message).must_equal "Not authorized: Testapp::Policies::WorkOrdersPolicy (allow :update)"
    end

    it "still checks a signed-out user first" do
      _(update.authorized?(nil, record: own_open)).must_equal false
      _ { update.authorize!(nil, record: own_open) }.must_raise Rokku::NotSignedIn
    end

    it "raises for a nil record: a 404 is the action's job, not a permission question" do
      error = _ { update.authorize!(technician, record: nil) }.must_raise Rokku::Error

      _(error.message).must_include "the record is nil"
    end
  end

  describe "index_scope" do
    let(:index) { Testapp::Actions::WorkOrders::Index.new }

    it "returns the filter from the index lines, for the repo to call" do
      viewer = StaffUser.new(id: 4, roles: ["viewer"], company_id: 3, project_ids: [])

      _(index.list_filter(viewer).call(FakeRelation.new).query).must_equal "work_orders WHERE company_id = 3"
    end

    it "raises NotSignedIn for nil" do
      _ { index.list_filter(nil) }.must_raise Rokku::NotSignedIn
    end
  end
end
