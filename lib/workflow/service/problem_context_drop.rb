# frozen_string_literal: true

module Workflow
  module Service
    class ProblemContextDrop < ItilContextDrop
      def priority
        Itil::ProblemConstants.translate_priority_name(@source.priority)
      end

      def impact
        Itil::ProblemConstants.translate_impact_name(@source.impact)
      end

      private

      def multiselect_fields?(method)
        false
      end

      def module_name
        "problem"
      end
    end
  end
end
