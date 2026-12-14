# frozen_string_literal: true

require_relative "lib/clayrb/reactive/version"

Gem::Specification.new do |spec|
  spec.name = "clayrb-reactive"
  spec.version = Clayrb::Reactive::VERSION
  spec.summary = "Reactive components, events and on-demand frames for clayrb (Vue/Solid style)"
  spec.license = "Zlib"
  spec.authors = ["clayrb contributors"]
  spec.required_ruby_version = ">= 3.2"

  spec.files = Dir["lib/**/*.rb", "README.md", "LICENSE*"]
  spec.require_paths = ["lib"]

  spec.add_dependency "clayrb", "~> 0.1"
  spec.add_dependency "clayrb-signals", "~> 0.1"
end
