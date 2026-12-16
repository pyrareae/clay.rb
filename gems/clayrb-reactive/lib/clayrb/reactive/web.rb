# frozen_string_literal: true

require "clayrb/web" # needs the clayrb-web gem, inside ruby.wasm
require_relative "../reactive"

module Clayrb
  module Reactive
    # Runs an App on a <canvas> in the browser (Ruby in ruby.wasm). Frames
    # are laid out and drawn on an animation frame only when the app is
    # dirty; otherwise nothing runs until input or the next timer.
    #
    #     Clayrb::Reactive::Web.run("#app", root: MyApp, background: "#1e1e2e")
    #
    # Unlike the terminal and raylib hosts this returns at once: the
    # browser owns the event loop. Layout units are CSS pixels.
    module Web
      module_function

      # @param canvas [String, JS::Object] CSS selector or <canvas> element
      # @param app_options App.new options (clock:, ...)
      # @param window_options Clayrb::Web.window options (fonts:, background:, ...)
      # @return [Host] (#app, #window, #stop)
      def run(canvas = "canvas", root: nil, props: {}, app_options: {}, **window_options, &block)
        window = Clayrb::Web.window(canvas, **window_options)
        app = App.new(width: window.width, height: window.height, measure_text: window.renderer,
                      root: root, props: props, **app_options, &block)
        Host.new(window, app).start
      end

      # Connects a Clayrb::Web::Window's input and frames to an App.
      class Host
        attr_reader :window, :app

        def initialize(window, app)
          @window = window
          @app = app
          @timer = nil
          @timer_due = nil
          @stopped = false
        end

        def start
          w = @window
          w.on(:pointer) { |x, y, down| input { @app.pointer(x, y, down: down) } }
          w.on(:wheel) { |dx, dy| input { @app.wheel(dx, dy) } }
          w.on(:key) { |sym, mods| input { @app.key(sym, mods: mods) } }
          w.on(:text) { |str| input { @app.text(str) } }
          w.on(:resize) { |width, height| @app.resize(width, height) }
          w.on(:image) { @app.invalidate! }
          @app.on_wake = -> { schedule }
          schedule
          self
        end

        # Stops drawing and disposes the app.
        def stop
          @stopped = true
          @app.on_wake = nil
          cancel_timer
          @app.dispose
        end

        def stopped? = @stopped

        private

        def input
          yield
          schedule
        end

        # Asks for an animation frame if there's something to draw or run,
        # otherwise sets a timeout for the next timer.
        def schedule
          return if @stopped
          return stop if @app.quit?

          wait = @app.next_timeout
          if wait.nil?
            cancel_timer
          elsif wait.zero?
            cancel_timer
            @window.request_frame { frame }
          else
            due = @app.now + wait
            return if @timer && @timer_due <= due

            cancel_timer
            @timer_due = due
            @timer = @window.timeout(wait) do
              @timer = nil
              tick
            end
          end
        end

        def frame
          @app.tick
          @window.render(@app.frame) if @app.dirty?
        rescue StandardError => e
          warn e.full_message
        ensure
          schedule
        end

        def tick
          @app.tick
        rescue StandardError => e
          warn e.full_message
        ensure
          schedule
        end

        def cancel_timer
          @window.clear_timeout(@timer) if @timer
          @timer = nil
          @timer_due = nil
        end
      end
    end
  end
end
