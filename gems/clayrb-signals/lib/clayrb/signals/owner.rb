# frozen_string_literal: true

module Clayrb
  module Signals
    # Anything that owns reactive nodes created while it runs (Solid's owner,
    # Vue's effect scope). Disposing an owner disposes what it owns and runs
    # its cleanups, children first, newest first.
    class Owner
      # @param parent [Owner, nil] defaults to the current owner
      def initialize(parent: Runtime.owner)
        @parent = parent
        @owned = nil
        @cleanups = nil
        @disposed = false
        parent&.adopt(self)
      end

      attr_reader :parent

      def disposed? = @disposed

      # Registers a block to run when this owner is disposed (and, for an
      # effect or computed, before it re-runs).
      def on_cleanup(&block)
        raise ArgumentError, "on_cleanup needs a block" unless block

        if @disposed
          block.call
        else
          (@cleanups ||= []) << block
        end
        block
      end

      def dispose
        return if @disposed

        @disposed = true
        @parent&.forget(self)
        @parent = nil
        clean_up
      end

      # @api private
      def adopt(child)
        (@owned ||= {}.compare_by_identity)[child] = true
      end

      # @api private
      def forget(child)
        @owned&.delete(child)
      end

      private

      # Disposes owned nodes and runs cleanups. Every cleanup runs even if one
      # raises; the first error is re-raised at the end.
      def clean_up
        error = nil
        if (owned = @owned)
          @owned = nil
          owned.keys.reverse_each do |child|
            child.dispose
          rescue StandardError => e
            error ||= e
          end
        end
        if (cleanups = @cleanups)
          @cleanups = nil
          cleanups.reverse_each do |cleanup|
            cleanup.call
          rescue StandardError => e
            error ||= e
          end
        end
        raise error if error
      end
    end

    # A plain owner you run code in and dispose later (Vue's effectScope,
    # Solid's createRoot).
    #
    #     scope = Clayrb::Signals::Scope.new
    #     scope.run { effect { puts count.value } }
    #     scope.dispose   # stops the effect
    class Scope < Owner
      # Runs the block with this scope as owner, untracked. Returns its value.
      def run(&block)
        raise Error, "scope was disposed" if @disposed

        Runtime.with(nil, self, &block)
      end
    end

    class Error < StandardError; end
  end
end
