# frozen_string_literal: true

module Va
  module Evaluators
    class ChangeEvaluator < ObjectEvaluatorBase
      include Workflow::Evaluators::Helpers
      include CommonObjectEvaluatorMixin

      def evaluate_object_type
        "itil_changes"
      end

      def evaluate_model_name
        "Itil::Change"
      end

      def blueprint_class
        Change::ChangeBlueprint
      end

      def full_view_name
        :workflow_evaluator_view
      end

      def scoper_method
        :itil_changes
      end

      def fetch_strategy
        :scoper
      end

      def json_response?
        false
      end
    end
  end
end
