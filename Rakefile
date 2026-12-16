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

desc "Build the docs site into site/: the guide (docs/), API docs (site/api), ruby.wasm (site/wasm)"
task docs: %w[docs:guide docs:api docs:wasm]

namespace :docs do
  SITE = File.join(__dir__, "site")

  desc "Build the guide and tutorial (docs/*.md) into site/"
  task(:guide) { ruby "docs/build.rb", SITE }

  desc "Build the combined API docs for all gems into site/api (see .yardopts)"
  task(:api) { sh "bundle exec yard doc" }

  # The examples need ruby.wasm with clayrb (rake web:wasm). It's shipped
  # gzipped and inflated in the browser, as not every static host
  # compresses .wasm.
  desc "Copy web/dist/ruby.wasm (gzipped) into site/wasm for the runnable examples"
  task :wasm do
    require "zlib"
    wasm = File.join(__dir__, "web/dist/ruby.wasm")
    unless File.exist?(wasm)
      warn "docs:wasm: #{wasm} is missing, so the examples won't run (build it with rake web:wasm)"
      next
    end
    mkdir_p File.join(SITE, "wasm")
    dest = File.join(SITE, "wasm/ruby.wasm.gz")
    Zlib::GzipWriter.open(dest, Zlib::BEST_COMPRESSION) { |gz| gz.write(File.binread(wasm)) }
    puts "#{dest}: #{File.size(dest) / 1024 / 1024} MB"
  end

  desc "Serve site/ at http://localhost:8000 (PORT=...)"
  task(:serve) { ruby "web/serve.rb", SITE }

  desc "Serve the API docs at http://localhost:8808, reloading on change"
  task("api:serve") { sh "bundle exec yard server --reload" }
end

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

namespace :gems do
  PKG = File.join(__dir__, "pkg")

  def gem_version(name)
    spec = Dir.chdir(File.join(__dir__, "gems", name)) { Gem::Specification.load("#{name}.gemspec") }
    spec.version.to_s
  end

  def published?(name, version)
    require "net/http"
    require "json"
    # The query string bypasses the CDN, which can keep serving a cached 404
    # for a while after a gem's first push.
    res = Net::HTTP.get_response(URI("https://rubygems.org/api/v1/versions/#{name}.json?t=#{Time.now.to_i}"))
    return false if res.is_a?(Net::HTTPNotFound)
    res.value # raise on any other non-2xx
    JSON.parse(res.body).any? { |v| v["number"] == version }
  end

  desc "Build every gem into pkg/"
  task :build do
    mkdir_p PKG
    GEMS.each do |name|
      out = File.join(PKG, "#{name}-#{gem_version(name)}.gem")
      Dir.chdir(File.join(__dir__, "gems", name)) { sh "gem", "build", "#{name}.gemspec", "-o", out }
    end
  end

  def ask_otp(prompt)
    abort "gems:publish: no terminal to ask for an OTP code; set GEM_HOST_OTP_CODE" unless $stdin.tty?
    print prompt
    code = $stdin.gets.to_s.strip
    abort "gems:publish: no OTP code given" if code.empty?
    ENV["GEM_HOST_OTP_CODE"] = code
  end

  task :clean_tree do
    abort "gems:publish: commit your changes first" unless `git status --porcelain`.strip.empty?
  end

  # GEMS is in dependency order, so each gem's dependencies go up first.
  # Versions already on rubygems.org are skipped, so a run that stopped
  # partway can be rerun. The OTP code is asked for once (or taken from
  # GEM_HOST_OTP_CODE) and reused for every push; if a push fails, most
  # likely because the code expired, it asks for a fresh one and retries.
  desc "Test, build and push every gem not yet on rubygems.org, then tag vX.Y.Z"
  task publish: %i[clean_tree test build] do
    GEMS.each do |name|
      version = gem_version(name)
      if published?(name, version)
        puts "#{name} #{version} is already on rubygems.org, skipping"
        next
      end
      ask_otp("OTP code for rubygems.org: ") unless ENV["GEM_HOST_OTP_CODE"]
      gem = File.join(PKG, "#{name}-#{version}.gem")
      attempts = 0
      until system("gem", "push", gem)
        attempts += 1
        abort "gems:publish: pushing #{name} failed #{attempts} times, giving up" if attempts >= 3
        ask_otp("Pushing #{name} failed (expired code?). New OTP code: ")
      end
    end
    tag = "v#{gem_version('clayrb')}"
    sh "git", "tag", tag unless system("git", "rev-parse", "-q", "--verify", "refs/tags/#{tag}", out: File::NULL)
    puts "Published. Push the tag with: git push origin #{tag}"
  end
end

desc "Run every gem's tests, then the integration suite"
task test: GEMS.map { |g| "test:#{g}" } + ["test:integration"]

task default: :test
