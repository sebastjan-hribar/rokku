# frozen_string_literal: true

require "test_helper"

# The generator: Policies:: namespace (fix 4), one allow line per REST
# action with an empty role list (phase 2).
describe "Commands.generate_policy" do
  # The generator writes relative to the current directory, like the CLI.
  def in_tmpdir(&block)
    Dir.mktmpdir { |dir| Dir.chdir(dir, &block) }
  end

  def generate(name, **options)
    path = nil
    _ { path = Commands.generate_policy(name, **options) }.must_output(/Generated policy/)
    path
  end

  it "writes a main app policy as <App>::Policies::<Name>Policy" do
    in_tmpdir do
      path = generate("tasks", app_name: "testapp")

      _(path).must_equal "app/policies/tasks_policy.rb"
      source = File.read(path)
      _(source).must_include "module Testapp\n  module Policies\n    class TasksPolicy < Rokku::Policy"
    end
  end

  it "writes a slice policy as <Slice>::Policies::<Name>Policy" do
    in_tmpdir do
      path = generate("tickets", slice_name: "admin")

      _(path).must_equal "slices/admin/policies/tickets_policy.rb"
      _(File.read(path)).must_include "module Admin\n  module Policies\n    class TicketsPolicy < Rokku::Policy"
    end
  end

  it "camelizes multi-part names" do
    in_tmpdir do
      app_path = generate("chess_openings", app_name: "chess_base")
      slice_path = generate("user_tickets", slice_name: "Chess_admin")

      _(File.read(app_path)).must_include "module ChessBase\n  module Policies\n    class ChessOpeningsPolicy < Rokku::Policy"
      _(slice_path).must_equal "slices/chess_admin/policies/user_tickets_policy.rb"
      _(File.read(slice_path)).must_include "module ChessAdmin"
    end
  end

  it "writes an allow line with an empty role list for every REST action" do
    in_tmpdir do
      source = File.read(generate("tasks", app_name: "testapp"))

      %w[index show new create edit update destroy].each do |action|
        _(source).must_match(/^\s+allow :#{action}, roles: %w\[\]$/)
      end
      _(source).wont_match(/@authorized_roles/)
    end
  end

  it "generates a policy that Rokku finds and that denies by default" do
    in_tmpdir do
      load File.expand_path(generate("books", app_name: "generated_app"))
      action_class = Class.new(FakeAction)
      GeneratedApp.const_set(:Actions, Module.new)
      GeneratedApp::Actions.const_set(:Books, Module.new)
      GeneratedApp::Actions::Books.const_set(:New, action_class)

      _(action_class.new.authorized?(RolesUser.new(id: 1, roles: ["admin"]))).must_equal false
    ensure
      Object.send(:remove_const, :GeneratedApp) if Object.const_defined?(:GeneratedApp, false)
    end
  end

  it "leaves an existing policy untouched" do
    in_tmpdir do
      path = generate("tasks", app_name: "testapp")
      File.write(path, "# edited by hand\n")

      _ { Commands.generate_policy("tasks", app_name: "testapp") }.must_output(/already exists/)
      _(File.read(path)).must_equal "# edited by hand\n"
    end
  end

  it "requires an app or a slice name" do
    _ { Commands.generate_policy("tasks") }.must_raise ArgumentError
  end
end
