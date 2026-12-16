# frozen_string_literal: true

# The Ruby half of the docs playground (docs/assets/playground.js), loaded
# once per page into ruby.wasm.
#
# Each example runs in a fresh anonymous module, so examples (and reruns of
# one) can define the same class names without clashing, and in its own
# signals scope, so its effects stop when it's rerun. Its canvas is the
# default one: `Clayrb::Reactive::Web.run(root: App)` and
# `Clayrb::Web.window` without a selector draw on the example's canvas.
require "js"
require "clayrb"
require "clayrb/web"
require "clayrb/reactive/web"

module Playground
  # What one example run started, to tear down before it runs again.
  Run = Struct.new(:id, :canvas, :scope, :hosts, :windows)

  @runs = {}
  @current = nil

  class << self
    attr_reader :current

    # Runs `code` for the example `id`, drawing on `canvas` (a JS element or
    # nil). Errors are printed, not raised: they belong in the output pane.
    def run(id, code, canvas)
      stop(id)
      canvas = nil if canvas == JS::Null || canvas == JS::Undefined
      run = @runs[id] = Run.new(id, canvas, Clayrb::Signals::Scope.new(parent: nil), [], [])
      sandbox = Module.new
      sandbox.extend(sandbox) # top-level `include` / `def` work as in a script
      @current = run
      run.scope.run { sandbox.module_eval(code, "example.rb", 1) }
      true
    rescue ScriptError, StandardError => e
      report(e)
      false
    ensure
      @current = nil
    end

    def stop(id)
      run = @runs.delete(id) or return
      run.hosts.each { |h| h.stop unless h.stopped? }
      run.windows.each(&:close)
      run.scope.dispose
    rescue StandardError => e
      report(e)
    end

    def report(error)
      lines = error.full_message(highlight: false).lines
      # Frames after the example's last one are the playground's own
      # (signal scopes, module_eval): noise to the reader.
      last = lines.rindex { |l| l.include?("example.rb:") }
      lines = lines[0..last] if last
      warn lines.join
    end

    # @api private: the hooks below register what an example starts.
    def track_window(window)
      @current&.windows&.push(window)
      window
    end

    def track_host(host)
      @current&.hosts&.push(host)
      host
    end

    def canvas_for(selector)
      return selector unless selector == "canvas" && @current

      @current.canvas or raise ArgumentError, "this example has no canvas (it's an output-only example)"
    end
  end

  module WindowHook
    def window(canvas = "canvas", **options)
      options = { capture_wheel: :focused }.merge(options)
      Playground.track_window(super(Playground.canvas_for(canvas), **options))
    end
  end
  Clayrb::Web.singleton_class.prepend(WindowHook)

  module HostHook
    def run(...) = Playground.track_host(super)
  end
  Clayrb::Reactive::Web.singleton_class.prepend(HostHook)
end
