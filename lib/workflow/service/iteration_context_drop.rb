# frozen_string_literal: true

module Workflow
  module Service
    class IterationContextDrop < BaseDrop
      delegate :source, to: :actual_source

      def before_method(method)
        if actual_source.respond_to?(method)
          actual_source.safe_send(method)
        else
          super
        end
      end

      def actual_source
        @source
      end
    end
  end
end
