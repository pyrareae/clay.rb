# frozen_string_literal: true

require_relative "lib/clayrb/ui/version"

Gem::Specification.new do |spec|
  spec.name = "clayrb"
  spec.version = Clayrb::UI::VERSION
  spec.summary = "Idiomatic block DSL for building clay layouts in Ruby"
  spec.license = "Zlib"
  spec.authors = ["clayrb contributors"]
  spec.required_ruby_version = ">= 3.2"

  spec.files = Dir["lib/**/*.rb", "README.md", "LICENSE*"]
  spec.require_paths = ["lib"]

  spec.add_dependency "clayrb-core", "~> 0.1"
end
