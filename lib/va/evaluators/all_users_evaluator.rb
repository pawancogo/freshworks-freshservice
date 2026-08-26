# frozen_string_literal: true

module Va
  module Evaluators
    class AllUsersEvaluator < ObjectEvaluatorBase
      include Workflow::Evaluators::Helpers
      include CommonObjectEvaluatorMixin

      def fetch_strategy
        :scoper
      end

      def evaluate_model_name
        'User'
      end

      def default_object_type
        'all_users'
      end

      def blueprint_class
        UserBlueprint
      end

      # Override to specify the full view name for agent rendering
      def full_view_name
        :workflow_evaluator_user_basic_view
      end
    end
  end
end
