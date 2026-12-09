# frozen_string_literal: true

require_relative "lib/rokku/version"

Gem::Specification.new do |spec|
  spec.name = "rokku"
  spec.version = Rokku::VERSION
  spec.authors = ["Sebastjan Hribar"]
  spec.email = ["sebastjan.hribar@gmail.com"]

  spec.summary = "Rokku is a small authorization library for Hanami projects."
  spec.homepage = "https://github.com/sebastjan-hribar/rokku"
  spec.license = "MIT"
  # Hanami 3 requires Ruby 3.3; Rokku also uses Data.define (3.2+).
  spec.required_ruby_version = ">= 3.3"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/master/CHANGELOG.md"

  # Specify which files should be added to the gem when it is released.
  # The `git ls-files -z` loads the files in the RubyGem that have been added into git.
  spec.files = Dir.chdir(__dir__) do
    `git ls-files -z`.split("\x0").reject { |f| f.match(%r{^(test|spec|features)/}) }
  end
  spec.bindir = "bin"
  spec.executables = ["rokku"]
  spec.require_paths = ["lib"]

  # No runtime dependencies: Rokku must not depend on Hanami.
  spec.add_development_dependency "bundler", "~> 2.0"
  spec.add_development_dependency "rake", "~> 13.0"
  spec.add_development_dependency "minitest", "~> 5.25"
  spec.add_development_dependency "standard", "~> 1.40"
end
