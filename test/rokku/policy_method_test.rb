# frozen_string_literal: true

require "test_helper"

# The policy method comes from the action's name: snake_case plus "?".
describe Rokku::PolicyMethod do
  it "turns a one-word action into its method" do
    _(Rokku::PolicyMethod.for("Update")).must_equal :update?
    _(Rokku::PolicyMethod.for("Index")).must_equal :index?
  end

  it "snake_cases a custom action of several words" do
    _(Rokku::PolicyMethod.for("MarkDone")).must_equal :mark_done?
    _(Rokku::PolicyMethod.for("ExportCsvReport")).must_equal :export_csv_report?
  end

  it "keeps digits with their word" do
    _(Rokku::PolicyMethod.for("Step2")).must_equal :step2?
  end
end
