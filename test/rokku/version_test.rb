# frozen_string_literal: true

require "test_helper"

describe "Rokku::VERSION" do
  it "is a 3.x version" do
    _(Rokku::VERSION).must_match(/\A3\.\d+\.\d+/)
  end

  it "matches the gemspec's Ruby requirement" do
    spec = Gem::Specification.load(File.expand_path("../../rokku.gemspec", __dir__))

    _(spec.required_ruby_version.satisfied_by?(Gem::Version.new("3.3.0"))).must_equal true
    _(spec.required_ruby_version.satisfied_by?(Gem::Version.new("3.2.9"))).must_equal false
  end
end
