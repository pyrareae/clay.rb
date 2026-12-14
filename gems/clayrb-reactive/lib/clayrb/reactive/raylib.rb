# frozen_string_literal: true

require "clayrb/raylib" # needs the clayrb-raylib gem
require_relative "../reactive"

module Clayrb
  module Reactive
    # Runs an App in a raylib window. Frames are only laid out and drawn
    # when the app is dirty; in between the loop just polls input (at the
    # window's FPS) and runs timers.
    #
    #     Clayrb::Reactive::Raylib.run(root: MyApp, title: "demo", fonts: [...])
    #
    # Window options are Clayrb::Raylib.run's. Escape is delivered to the app
    # as a key (raylib's exit-on-Escape is turned off); closing the window or
    # App#quit! ends the loop.
    module Raylib
      R = ::Raylib

      module_function

      # @param app_options App.new options (root:, props:, clock:, ...)
      # @param window_options Clayrb::Raylib.run options (title:, width:, fonts:, ...)
      # Returns the App (disposed).
      def run(root: nil, props: {}, app_options: {}, **window_options, &block)
        app = nil
        Clayrb::Raylib.run(**window_options) do |window|
          app = App.new(width: window.width, height: window.height, measure_text: window.renderer,
                        root: root, props: props, **app_options, &block)
          Host.new(window, app, fps: window_options.fetch(:fps, 60)).run
        end
        app
      ensure
        app&.dispose
      end

      # The input/draw loop for an App in a Clayrb::Raylib::Window.
      class Host
        KEYS = {
          R::KEY_ENTER => :enter, R::KEY_KP_ENTER => :enter, R::KEY_TAB => :tab, R::KEY_BACKSPACE => :backspace,
          R::KEY_DELETE => :delete, R::KEY_INSERT => :insert, R::KEY_ESCAPE => :escape,
          R::KEY_UP => :up, R::KEY_DOWN => :down, R::KEY_LEFT => :left, R::KEY_RIGHT => :right,
          R::KEY_HOME => :home, R::KEY_END => :end, R::KEY_PAGE_UP => :page_up, R::KEY_PAGE_DOWN => :page_down
        }.merge((1..12).to_h { |i| [R.const_get(:"KEY_F#{i}"), :"f#{i}"] })
                .merge(("A".."Z").to_h { |l| [R.const_get(:"KEY_#{l}"), l.downcase.to_sym] })
                .merge((0..9).to_h { |d| [R.const_get(:"KEY_#{%w[ZERO ONE TWO THREE FOUR FIVE SIX SEVEN EIGHT NINE][d]}"), :"#{d}"] })
                .freeze

        # Keys that repeat while held: code => symbol.
        REPEATING = KEYS.select do |_, sym|
          %i[enter tab backspace delete up down left right home end page_up page_down].include?(sym)
        end.freeze

        attr_reader :window, :app

        def initialize(window, app, fps: 60)
          @window = window
          @app = app
          @idle_wait = 1.0 / fps
          @pointer = nil
          @focused = nil
        end

        def run
          R.SetExitKey(R::KEY_NULL)
          while @window.open? && !@app.quit?
            feed_input
            @app.tick
            invalidate_on_window_changes
            if @app.dirty?
              @window.step(@app, input: false)
            else
              wait = @app.next_timeout
              # Ruby's sleep, not raylib's WaitTime: that one busy-waits.
              sleep(wait.nil? ? @idle_wait : wait.clamp(0.0, @idle_wait))
              R.PollInputEvents()
            end
          end
        end

        private

        def feed_input
          mouse = R.GetMousePosition()
          pointer = [mouse.x, mouse.y, R.IsMouseButtonDown(R::MOUSE_BUTTON_LEFT)]
          if pointer != @pointer
            @pointer = pointer
            @app.pointer(pointer[0], pointer[1], down: pointer[2])
          end
          wheel = R.GetMouseWheelMoveV()
          speed = @window.scroll_speed
          @app.wheel(wheel.x * speed, wheel.y * speed) unless wheel.x.zero? && wheel.y.zero?
          feed_keys
        end

        def feed_keys
          mods = modifiers
          pressed = {}
          while (code = R.GetKeyPressed()) != 0
            pressed[code] = true
            sym = KEYS[code] or next
            # Letters and digits without Ctrl/Alt arrive as text instead.
            next if sym.length == 1 && (mods & %i[ctrl alt]).empty?

            @app.key(sym, mods: mods)
          end
          REPEATING.each do |code, sym|
            next unless !pressed[code] && R.IsKeyPressedRepeat(code)

            @app.key(sym, mods: mods)
          end
          while (char = R.GetCharPressed()) != 0
            @app.text([char].pack("U")) if (mods & %i[ctrl alt]).empty?
          end
        end

        def modifiers
          mods = []
          mods << :shift if R.IsKeyDown(R::KEY_LEFT_SHIFT) || R.IsKeyDown(R::KEY_RIGHT_SHIFT)
          mods << :ctrl if R.IsKeyDown(R::KEY_LEFT_CONTROL) || R.IsKeyDown(R::KEY_RIGHT_CONTROL)
          mods << :alt if R.IsKeyDown(R::KEY_LEFT_ALT) || R.IsKeyDown(R::KEY_RIGHT_ALT)
          mods
        end

        # Without a compositor, a window that was covered or resized needs
        # redrawing even if the app didn't change.
        def invalidate_on_window_changes
          focused = R.IsWindowFocused()
          @app.invalidate! if R.IsWindowResized() || focused != @focused
          @focused = focused
          @app.resize(@window.width, @window.height)
        end
      end
    end
  end
end
