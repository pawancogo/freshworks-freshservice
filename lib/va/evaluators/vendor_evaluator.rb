# frozen_string_literal: true

module Va
  module Evaluators
    class VendorEvaluator < ObjectEvaluatorBase
      include Workflow::Evaluators::Helpers
      include CommonObjectEvaluatorMixin

      def fetch_strategy
        :scoper
      end

      def evaluate_object_type
        "vendors"
      end

      def scoper_method
        "itil_vendors"
      end

      def evaluate_model_name
        "Itil::Vendor"
      end

      def blueprint_class
        Cmdb::VendorBlueprint
      end

      # Override to specify the full view name for agent rendering
      def full_view_name
        :workflow_evaluator_basic_view
      end
    end
  end
end
