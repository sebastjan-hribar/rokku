# frozen_string_literal: true

require "test_helper"

# Fix 6: the resource is everything between Actions
# and the last segment.
describe Rokku::Target do
  describe ".from_class_name" do
    it "reads a main app action" do
      target = Rokku::Target.from_class_name("Fsm::Actions::WorkOrders::Update")

      _(target.namespace).must_equal "Fsm"
      _(target.resource).must_equal ["WorkOrders"]
      _(target.action).must_equal "Update"
    end

    it "reads a slice action" do
      target = Rokku::Target.from_class_name("Admin::Actions::Tasks::New")

      _(target.namespace).must_equal "Admin"
      _(target.resource).must_equal ["Tasks"]
    end

    it "keeps the whole resource path of a nested action" do
      target = Rokku::Target.from_class_name("Fsm::Actions::Admin::Users::Index")

      _(target.resource).must_equal %w[Admin Users]
      _(target.action).must_equal "Index"
    end

    it "keeps a namespace of several segments" do
      target = Rokku::Target.from_class_name("Fsm::Web::Actions::Tasks::New")

      _(target.namespace).must_equal "Fsm::Web"
      _(target.resource).must_equal ["Tasks"]
    end

    it "raises TargetNotInferable without an Actions segment, naming the convention" do
      error = _ { Rokku::Target.from_class_name("Fsm::Services::Mailer") }.must_raise Rokku::TargetNotInferable

      _(error.message).must_include "Fsm::Services::Mailer"
      _(error.message).must_include "<Namespace>::Actions::<Resource>::<Action>"
    end

    it "raises TargetNotInferable when the action segment is missing" do
      _ { Rokku::Target.from_class_name("Fsm::Actions::Tasks") }.must_raise Rokku::TargetNotInferable
    end

    it "raises TargetNotInferable when nothing comes before Actions" do
      _ { Rokku::Target.from_class_name("Actions::Tasks::New") }.must_raise Rokku::TargetNotInferable
    end

    it "raises TargetNotInferable for an anonymous class" do
      _ { Rokku::Target.from_class_name(nil) }.must_raise Rokku::TargetNotInferable
    end
  end
end
