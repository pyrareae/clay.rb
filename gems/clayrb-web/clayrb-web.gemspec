# frozen_string_literal: true

require_relative "lib/clayrb/web/version"

Gem::Specification.new do |spec|
  spec.name = "clayrb-web"
  spec.version = Clayrb::Web::VERSION
  spec.summary = "Browser (canvas) renderer for clay layouts, for Ruby running in ruby.wasm"
  spec.license = "Zlib"
  spec.authors = ["clayrb contributors"]
  spec.required_ruby_version = ">= 3.2"

  spec.files = Dir["lib/**/*.rb", "js/*.js", "README.md", "LICENSE*"]
  spec.require_paths = ["lib"]

  spec.add_dependency "clayrb-core", "~> 0.1"
  # Clayrb::Web::Window (the browser glue) needs the js gem, which only
  # works inside ruby.wasm; the renderer and encoder don't.
end
