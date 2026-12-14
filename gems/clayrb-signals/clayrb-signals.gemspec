# frozen_string_literal: true

require_relative "lib/clayrb/signals/version"

Gem::Specification.new do |spec|
  spec.name = "clayrb-signals"
  spec.version = Clayrb::Signals::VERSION
  spec.summary = "Fine-grained reactivity (signals, computeds, effects) in the style of Vue and Solid"
  spec.license = "Zlib"
  spec.authors = ["clayrb contributors"]
  spec.required_ruby_version = ">= 3.2"

  spec.files = Dir["lib/**/*.rb", "README.md", "LICENSE*"]
  spec.require_paths = ["lib"]
end
