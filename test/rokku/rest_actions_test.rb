# frozen_string_literal: true

require "test_helper"

describe Rokku::RestActions do
  it "maps each REST action to its policy method" do
    _(Rokku::RestActions::PERMISSIONS.values).must_equal %i[new? create? show? index? edit? update? destroy?]
  end

  it "accepts class-name, lowercase and symbol spellings" do
    _(Rokku::RestActions.permission_for("Update")).must_equal :update?
    _(Rokku::RestActions.permission_for("update")).must_equal :update?
    _(Rokku::RestActions.permission_for(:update)).must_equal :update?
  end

  it "returns nil for any other action, so nothing is built at runtime" do
    _(Rokku::RestActions.permission_for("Archive")).must_be_nil
    _(Rokku::RestActions.permission_for("MarkDone")).must_be_nil
  end
end
