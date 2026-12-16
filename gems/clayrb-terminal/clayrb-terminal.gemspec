# frozen_string_literal: true

require_relative "lib/clayrb/terminal/version"

Gem::Specification.new do |spec|
  spec.name = "clayrb-terminal"
  spec.version = Clayrb::Terminal::VERSION
  spec.summary = "Terminal (ANSI / plain text) renderer for clay layouts"
  spec.license = "Zlib"
  spec.authors = ["pyrareae"]
  spec.required_ruby_version = ">= 3.2"
  spec.homepage = "https://pyrareae.github.io/clay.rb/"
  spec.metadata = {
    "homepage_uri" => spec.homepage,
    "source_code_uri" => "https://github.com/pyrareae/clay.rb/tree/main/gems/clayrb-terminal",
    "documentation_uri" => "https://pyrareae.github.io/clay.rb/api/",
    "bug_tracker_uri" => "https://github.com/pyrareae/clay.rb/issues",
    "rubygems_mfa_required" => "true"
  }

  spec.files = Dir["lib/**/*.rb", "README.md", "LICENSE*"]
  spec.require_paths = ["lib"]

  spec.add_dependency "clayrb-core", "~> 0.1"
end
