# frozen_string_literal: true

require "test_helper"

# Fix 7: roles come from user.roles only, as an array of strings.
describe Rokku::Roles do
  it "keeps an array of roles" do
    _(Rokku::Roles.for(RolesUser.new(id: 1, roles: %w[admin dispatcher]))).must_equal %w[admin dispatcher]
  end

  it "wraps a single role string (Rokku 2 apps)" do
    _(Rokku::Roles.for(RolesUser.new(id: 1, roles: "admin"))).must_equal ["admin"]
  end

  it "converts symbols to strings" do
    _(Rokku::Roles.for(RolesUser.new(id: 1, roles: [:admin, "viewer"]))).must_equal %w[admin viewer]
  end

  it "drops nil and empty entries" do
    _(Rokku::Roles.for(RolesUser.new(id: 1, roles: ["admin", nil, ""]))).must_equal ["admin"]
  end

  it "returns no roles when roles is nil" do
    _(Rokku::Roles.for(RolesUser.new(id: 1, roles: nil))).must_equal []
  end

  it "raises Rokku::Error for a user without a roles method" do
    error = _ { Rokku::Roles.for(NoRolesUser.new(id: 1)) }.must_raise Rokku::Error

    _(error.message).must_include "NoRolesUser has no #roles method"
  end

  it "does not fall back to a single role column" do
    single_role_user = Data.define(:id, :role).new(id: 1, role: "admin")

    _ { Rokku::Roles.for(single_role_user) }.must_raise Rokku::Error
  end
end
