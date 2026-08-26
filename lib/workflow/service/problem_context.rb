# frozen_string_literal: true

module Workflow
  module Service
    class ProblemContext < IterationContextBase
      def initialize(attrs = {}, key = nil)
        super(attrs, key)
      end

      def group_id
        @group&.id
      end

      def owner_id
        @agent&.id
      end

      def to_liquid
        @liquid_drop ||= ProblemContextDrop.new(self)
      end
    end
  end
end
