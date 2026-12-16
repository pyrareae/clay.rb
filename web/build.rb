# frozen_string_literal: true

# Builds ruby.wasm with clayrb: `rbwasm build` (args are passed through),
# without OpenSSL. Run through `bundle exec rake web:wasm` from the
# repository root.
#
# OpenSSL is left out twice:
# - rbwasm first builds a host Ruby ("baseruby") from the same sources to
#   drive the cross build. Its openssl extension doesn't compile against
#   OpenSSL 4 (e.g. Fedora 45).
# - Cross-compiling OpenSSL for WebAssembly needs Perl modules (FindBin)
#   that minimal Perl installs lack.
# A canvas UI has no use for it, and the binary gets smaller.
require "ruby_wasm"
require "ruby_wasm/cli"

RubyWasm::BaseRubyProduct.prepend(Module.new do
  def build(executor)
    executor.mkdir_p product_build_dir
    @source.build(executor)
    return if Dir.exist?(install_dir)

    executor.system @source.configure_file, "--prefix=#{install_dir}", "--disable-install-doc",
                    "--with-out-ext=openssl", chdir: product_build_dir
    executor.system "make", "-j#{executor.process_count}", "install", chdir: product_build_dir
  end
end)

RubyWasm::CLI.prepend(Module.new do
  private

  def build_config(options)
    config = super
    config[:default_exts] = config[:default_exts].split(",").reject { |e| e == "openssl" }.join(",")
    config
  end
end)

RubyWasm::Build.prepend(Module.new do
  def initialize(...)
    super
    @crossruby.with_openssl(nil)
  end
end)

RubyWasm::CLI.new(stdout: $stdout, stderr: $stderr).run(["build", *ARGV])
