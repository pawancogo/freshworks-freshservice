# frozen_string_literal: true

module Workflow
  module Service
    class TaskContext < IterationContextBase
      def initialize(attrs = {}, key = nil)
        super(attrs, key)
      end

      def to_liquid
        @liquid_drop ||= TaskContextDrop.new(self)
      end

      def owner_id
        @agent&.id
      end

      def group_id
        @group&.id
      end
    end
  end
end
