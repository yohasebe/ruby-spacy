# frozen_string_literal: true

require_relative "lib/ruby-spacy/version"

Gem::Specification.new do |spec|
  spec.name        = "ruby-spacy"
  spec.version     = Spacy::VERSION
  spec.authors     = ["Yoichiro Hasebe"]
  spec.email       = ["yohasebe@gmail.com"]

  spec.summary     = "A wrapper module for using spaCy natural language processing library from the Ruby programming language using PyCall"
  spec.description = <<~DESC
    ruby-spacy is a wrapper module for using spaCy from the Ruby programming language via PyCall. This module aims to make it easy and natural for Ruby programmers to use spaCy. This module covers the areas of spaCy functionality for using many varieties of its language models, not for building ones.
  DESC

  spec.homepage      = "https://github.com/yohasebe/ruby-spacy"
  spec.license       = "MIT"
  spec.required_ruby_version = Gem::Requirement.new(">= 3.2")

  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/main/CHANGELOG.md"
  spec.metadata["rubygems_mfa_required"] = "true"

  # Specify which files should be added to the gem when it is released.
  # The `git ls-files -z` loads the files in the RubyGem that have been added into git.
  # `scripts/` holds release-time tooling that inspects the built gem; excluding it
  # keeps that tooling out of the package it checks. `.github/` configures the
  # repository on GitHub and is of no use once installed.
  spec.files = Dir.chdir(File.expand_path(__dir__)) do
    `git ls-files -z`.split("\x0").reject { |f| f.match(%r{\A(?:test|spec|features|scripts|\.github)/}) }
  end
  # spec.bindir        = "exe"
  # spec.executables   = spec.files.grep(%r{\Aexe/}) { |f| File.basename(f) }
  spec.require_paths = ["lib"]

  spec.add_development_dependency "bundler"
  spec.add_development_dependency "minitest"
  spec.add_development_dependency "minitest-mock" # minitest 6 split the mock/stub support into a separate gem
  spec.add_development_dependency "rake"
  spec.add_development_dependency "yard"

  spec.add_dependency "base64" # Required for Ruby 3.4+ (moved from default to bundled gem)
  spec.add_dependency "fiddle" # Required for Ruby 4.0+ (moved from default to bundled gem)
  spec.add_dependency "pycall", ">= 1.5.3", "< 2.0"
  spec.add_dependency "terminal-table", ">= 3.0", "< 5"

  # For more information and examples about making a new gem, checkout our
  # guide at: https://bundler.io/guides/creating_gem.html
end
