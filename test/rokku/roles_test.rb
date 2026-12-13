# frozen_string_literal: true

require "test_helper"

# Fix 7: roles come from user.roles, which must be an array of role names.
describe Rokku::Roles do
  it "returns the roles array" do
    _(Rokku::Roles.for(RolesUser.new(id: 1, roles: %w[admin dispatcher]))).must_equal %w[admin dispatcher]
  end

  it "accepts an array-like value such as a PostgreSQL array column" do
    pg_like = Class.new do
      def to_ary
        ["admin"]
      end
    end

    _(Rokku::Roles.for(RolesUser.new(id: 1, roles: pg_like.new))).must_equal ["admin"]
  end

  it "raises for a user without a roles method" do
    error = _ { Rokku::Roles.for(NoRolesUser.new(id: 1)) }.must_raise Rokku::Error

    _(error.message).must_include "NoRolesUser has no #roles method"
  end

  it "raises for a single role string instead of an array" do
    error = _ { Rokku::Roles.for(RolesUser.new(id: 1, roles: "admin")) }.must_raise Rokku::Error

    _(error.message).must_include "must be an array of role names"
  end

  it "raises for nil roles" do
    _ { Rokku::Roles.for(RolesUser.new(id: 1, roles: nil)) }.must_raise Rokku::Error
  end

  it "does not fall back to a single role column" do
    single_role_user = Data.define(:id, :role).new(id: 1, role: "admin")

    _ { Rokku::Roles.for(single_role_user) }.must_raise Rokku::Error
  end
end
