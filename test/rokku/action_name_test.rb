# frozen_string_literal: true

require "test_helper"

# The action name in allow lines comes from the action's class name: snake_case.
describe Rokku::ActionName do
  it "turns a one-word action into a symbol" do
    _(Rokku::ActionName.for("Update")).must_equal :update
    _(Rokku::ActionName.for("Index")).must_equal :index
  end

  it "snake_cases a custom action of several words" do
    _(Rokku::ActionName.for("MarkDone")).must_equal :mark_done
    _(Rokku::ActionName.for("ExportCsvReport")).must_equal :export_csv_report
  end

  it "keeps digits with their word" do
    _(Rokku::ActionName.for("Step2")).must_equal :step2
  end
end
