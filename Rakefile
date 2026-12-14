# frozen_string_literal: true

# Monorepo tasks. Each gem also has its own Rakefile and can be tested alone
# (`cd gems/clayrb-terminal && bundle exec rake test`).

require "rake/testtask"

GEMS = %w[clayrb-core clayrb clayrb-terminal clayrb-raylib clayrb-signals clayrb-reactive].freeze

def in_gem(name, task)
  Dir.chdir(File.join(__dir__, "gems", name)) { sh "bundle exec rake #{task}" }
end

desc "Compile the clayrb-core C extension"
task(:compile) { in_gem("clayrb-core", "compile") }

desc "Regenerate clayrb-core bindings from the vendored clay.h"
task(:generate) { in_gem("clayrb-core", "generate") }

namespace :test do
  GEMS.each do |name|
    desc "Run #{name}'s own test suite"
    task(name => :compile) { in_gem(name, "test") }
  end

  Rake::TestTask.new(:integration) do |t|
    t.description = "Run cross-gem tests (DSL + renderers, examples, snapshots)"
    t.libs << "test/integration"
    t.test_files = FileList["test/integration/**/*_test.rb"]
  end
  task integration: :compile
end

desc "Build API docs for clayrb-core (gems/clayrb-core/doc)"
task(:doc) { in_gem("clayrb-core", "doc") }

desc "Build the combined docs site for all gems into site/ (see .yardopts)"
task(:docs) { sh "bundle exec yard doc" }

desc "Serve the combined docs at http://localhost:8808, reloading on change"
task("docs:serve") { sh "bundle exec yard server --reload" }

desc "Per-phase frame timings (ROWS=1000)"
task bench: :compile do
  ruby "bench/frame_bench.rb", ENV.fetch("ROWS", "1000")
end

desc "Run every gem's tests, then the integration suite"
task test: GEMS.map { |g| "test:#{g}" } + ["test:integration"]

task default: :test
