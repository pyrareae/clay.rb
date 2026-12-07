# frozen_string_literal: true

require_relative "lib/clayrb/terminal/version"

Gem::Specification.new do |spec|
  spec.name = "clayrb-terminal"
  spec.version = Clayrb::Terminal::VERSION
  spec.summary = "Terminal (ANSI / plain text) renderer for clay layouts"
  spec.license = "Zlib"
  spec.authors = ["clayrb contributors"]
  spec.required_ruby_version = ">= 3.2"

  spec.files = Dir["lib/**/*.rb", "README.md", "LICENSE*"]
  spec.require_paths = ["lib"]

  spec.add_dependency "clayrb-core", "~> 0.1"
end
