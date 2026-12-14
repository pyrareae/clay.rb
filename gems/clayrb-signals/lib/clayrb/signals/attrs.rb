# frozen_string_literal: true

module Clayrb
  module Signals
    # Reactive attributes for plain classes: a model's fields become signals
    # and its derived values computeds, with ordinary reader/writer methods.
    #
    #     class Todo
    #       extend Clayrb::Signals::Attrs
    #       signal_attr :title, default: ""
    #       signal_attr(:tags) { [] }          # block: a fresh default per object
    #       computed_attr(:label) { "#{title} (#{tags.size})" }
    #     end
    #
    #     todo.title = "x"    # notifies readers of title and label
    #     todo.title_signal   # the Signal itself, e.g. for watch
    module Attrs
      def signal_attr(*names, default: nil, equals: nil, &default_block)
        names.each do |name|
          ivar = :"@__signal_#{name}"
          getter = :"#{name}_signal"
          define_method(getter) do
            instance_variable_get(ivar) ||
              instance_variable_set(ivar, Signal.new(default_block ? instance_exec(&default_block) : default,
                                                     equals: equals))
          end
          define_method(name) { __send__(getter).value }
          define_method(:"#{name}=") { |value| __send__(getter).value = value }
        end
      end

      # A lazily created computed, evaluated with the object as self. It isn't
      # owned by whatever first read it, so it lives as long as the object.
      def computed_attr(name, equals: nil, &block)
        raise ArgumentError, "computed_attr needs a block" unless block

        ivar = :"@__computed_#{name}"
        getter = :"#{name}_computed"
        define_method(getter) do
          instance_variable_get(ivar) ||
            instance_variable_set(ivar, Computed.new(equals: equals, parent: nil) { instance_exec(&block) })
        end
        define_method(name) { __send__(getter).value }
      end
    end
  end
end
