# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../lib", __dir__)

require "rokku"
require "rokku/commands/commands"
require "minitest/autorun"
require "tmpdir"

require_relative "support/fixtures"

module RokkuTestHelpers
  # Sets ENV keys for the block and restores them afterwards.
  def with_env(vars)
    saved = vars.keys.to_h { |key| [key, ENV[key]] }
    vars.each { |key, value| ENV[key] = value }
    yield
  ensure
    saved.each { |key, value| ENV[key] = value }
  end
end

Minitest::Spec.include RokkuTestHelpers
