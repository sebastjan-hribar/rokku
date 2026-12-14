# frozen_string_literal: true

require "test_helper"

# PolicyCheck's record check and list filter (phase 3).
describe "Rokku::PolicyCheck with records" do
  let(:technician) { StaffUser.new(id: 7, roles: ["technician"], company_id: 3, project_ids: []) }
  let(:own_open) { WorkOrder.new(id: 1, company_id: 3, technician_id: 7, project_id: 10, status: "open") }

  def check_for(action, policy_class: Testapp::Policies::WorkOrdersPolicy)
    Rokku::Check.new(policy_class: policy_class, action: action, action_class_name: "Testapp::Actions::WorkOrders::Whatever")
  end

  it "asks the policy about the record" do
    result = Rokku::PolicyCheck.call_for_record(check: check_for(:update), user: technician, roles: technician.roles, record: own_open)

    _(result).must_equal true
  end

  it "returns the index filter, whichever action asks" do
    filter = Rokku::PolicyCheck.index_filter(check: check_for(:show), user: technician, roles: ["viewer"])

    _(filter.call(FakeRelation.new).query).must_equal "work_orders WHERE company_id = 3"
  end

  it "raises for a Rokku 2 policy in both" do
    legacy = check_for(:index, policy_class: Testapp::Policies::LegacyPolicy)

    _ { Rokku::PolicyCheck.call_for_record(check: legacy, user: technician, roles: ["admin"], record: own_open) }.must_raise Rokku::Error
    _ { Rokku::PolicyCheck.index_filter(check: legacy, user: technician, roles: ["admin"]) }.must_raise Rokku::Error
  end
end
