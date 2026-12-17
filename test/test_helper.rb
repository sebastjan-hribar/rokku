# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../lib", __dir__)

require "rokku"
require "rokku/commands/commands"
require "minitest/autorun"
require "tmpdir"

require_relative "support/fixtures"
require_relative "support/record_fixtures"
require_relative "support/field_fixtures"
