# frozen_string_literal: true

module Va
  module Evaluators
    class ReleaseEvaluator < ObjectEvaluatorBase
      include Workflow::Evaluators::Helpers
      include CommonObjectEvaluatorMixin

      def evaluate_object_type
        "releases"
      end

      def evaluate_model_name
        "Itil::Release"
      end

      def blueprint_class
        Release::ReleaseBlueprint
      end

      def full_view_name
        :workflow_evaluator_view
      end

      def scoper_method
        :releases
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
