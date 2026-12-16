# frozen_string_literal: true

# Monorepo tasks. Each gem also has its own Rakefile and can be tested alone
# (`cd gems/clayrb-terminal && bundle exec rake test`).

require "rake/testtask"

GEMS = %w[clayrb-core clayrb clayrb-terminal clayrb-raylib clayrb-signals clayrb-reactive clayrb-web].freeze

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

namespace :web do
  WEB = File.join(__dir__, "web")
  DIST = File.join(WEB, "dist")
  # Ruby files the demos load, mounted at /app in the browser.
  WEB_APP_FILES = FileList["web/demos/*.rb", "examples/shared/*.rb", "examples/reactive_todo/**/*.rb"]

  def in_web_bundle(*cmd)
    Bundler.with_unbundled_env do
      sh({ "BUNDLE_GEMFILE" => File.join(WEB, "Gemfile") }, "bundle", "install", "--quiet")
      sh({ "BUNDLE_GEMFILE" => File.join(WEB, "Gemfile") }, "bundle", "exec", *cmd, chdir: WEB)
    end
  end

  desc "Build ruby.wasm (Ruby + clayrb, the C extension linked in) into web/dist (slow the first time)"
  task :wasm do
    mkdir_p DIST
    wasm = File.join(DIST, "ruby.wasm")
    in_web_bundle("ruby", "build.rb", "--ruby-version", ENV.fetch("RUBY_WASM_VERSION", "3.4"), "-o", wasm)
    # rbwasm keeps DWARF debug info (45 MB -> 27 MB without; DEBUG=1 keeps it).
    wasm_opt = File.join(WEB, "build/toolchain/binaryen/bin/wasm-opt")
    sh wasm_opt, "--strip-debug", "--all-features", wasm, "-o", wasm if !ENV["DEBUG"] && File.exist?(wasm_opt)
  end

  desc "Copy the page, clayrb-web.js and the demos' Ruby files into web/dist"
  task :assets do
    mkdir_p DIST
    cp "web/index.html", DIST
    cp "gems/clayrb-web/js/clayrb-web.js", DIST
    rm_rf File.join(DIST, "app")
    WEB_APP_FILES.each do |f|
      dest = File.join(DIST, "app", f.delete_prefix("web/"))
      mkdir_p File.dirname(dest)
      cp f, dest
    end
  end

  desc "Build everything for the browser into web/dist"
  task build: %i[wasm assets]

  desc "Serve web/dist at http://localhost:8000 (PORT=...)"
  task(:serve) { ruby "web/serve.rb" }
end

desc "Run every gem's tests, then the integration suite"
task test: GEMS.map { |g| "test:#{g}" } + ["test:integration"]

task default: :test
