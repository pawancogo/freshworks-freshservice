# frozen_string_literal: true

module Va
  module Evaluators
    class TaskEvaluator < ObjectEvaluatorBase
      include Workflow::Evaluators::Helpers
      include CommonObjectEvaluatorMixin

      def evaluate_object_type
        "itil_tasks"
      end

      def blueprint_class
        Itil::ItTaskBlueprint
      end

      def full_view_name
        :workflow_evaluator_view
      end

      def scoper_method
        :itil_tasks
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
