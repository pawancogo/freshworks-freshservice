# frozen_string_literal: true

module Va
  module Evaluators
    class ProblemEvaluator < ObjectEvaluatorBase
      include Workflow::Evaluators::Helpers
      include CommonObjectEvaluatorMixin

      def evaluate_object_type
        "problems"
      end

      def evaluate_model_name
        "Itil::Problem"
      end

      def blueprint_class
        Problem::ProblemBlueprint
      end

      def full_view_name
        :workflow_evaluator_view
      end

      def scoper_method
        :problems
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
