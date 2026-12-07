#!/usr/bin/env ruby
# frozen_string_literal: true

# Regenerates the C bindings from the vendored clay.h.
#
#   ruby tools/generate.rb            # write files, print report
#   ruby tools/generate.rb --check    # exit 1 if generated files are stale
#
# Requires only a C preprocessor (`cc -E`, override with $CC).

require "json"
require_relative "clay_header_parser"
require_relative "c_emitter"
require_relative "doc_extractor"
require_relative "yard_emitter"

root = File.expand_path("..", __dir__)
ext_dir = File.join(root, "ext", "clayrb_core")
header = File.join(ext_dir, "vendor", "clay.h")
check = ARGV.include?("--check")

version = File.read(header)[%r{^// VERSION: (\S+)}, 1] || "unknown"
ir = ClayrbGen::HeaderParser.new(ClayrbGen::HeaderParser.preprocess(header)).parse
emitter = ClayrbGen::CEmitter.new(ir, source_label: "vendor/clay.h (#{version})", clay_version: version)
files = emitter.generate
docs = ClayrbGen::DocExtractor.new(File.read(header)).extract
files[File.join("..", "..", "lib", "clayrb", "core", "generated_api_docs.rb")] =
  ClayrbGen::YardEmitter.new(ir, docs, emitter, clay_version: version).generate
files[File.join("..", "..", "data", "clay_api.json")] = JSON.pretty_generate(ir.merge(docs: docs)) + "\n"

stale = []
files.each do |rel, content|
  path = File.expand_path(rel, ext_dir)
  if check
    stale << path unless File.exist?(path) && File.read(path) == content
  else
    File.write(path, content)
    puts "wrote #{path.delete_prefix("#{root}/")}"
  end
end

unless emitter.report.empty?
  puts "\nNot bound automatically (review tools/overrides.rb if anything here is new):"
  emitter.report.each { |line| puts "  - #{line}" }
end

if check && stale.any?
  warn "\nGenerated files are stale:\n  #{stale.join("\n  ")}\nRun `rake generate`."
  exit 1
end
