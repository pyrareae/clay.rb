# frozen_string_literal: true

require_relative "lib/clayrb/core/version"

Gem::Specification.new do |spec|
  spec.name = "clayrb-core"
  spec.version = Clayrb::Core::VERSION
  spec.summary = "Low-level Ruby bindings for the clay UI layout library"
  spec.description = "Generated C-extension bindings for clay.h (https://github.com/nicbarker/clay). " \
                     "Renderer-agnostic: produces layout render commands."
  spec.license = "Zlib"
  spec.authors = ["pyrareae"]
  spec.required_ruby_version = ">= 3.2"
  spec.homepage = "https://pyrareae.github.io/clay.rb/"
  spec.metadata = {
    "homepage_uri" => spec.homepage,
    "source_code_uri" => "https://github.com/pyrareae/clay.rb/tree/main/gems/clayrb-core",
    "documentation_uri" => "https://pyrareae.github.io/clay.rb/api/",
    "bug_tracker_uri" => "https://github.com/pyrareae/clay.rb/issues",
    "rubygems_mfa_required" => "true"
  }

  spec.files = Dir["lib/**/*.rb", "ext/**/*.{c,h,rb}", "data/*.json", ".yardopts", "README.md", "LICENSE*"]
  spec.extensions = ["ext/clayrb_core/extconf.rb"]
  spec.require_paths = ["lib"]
end
