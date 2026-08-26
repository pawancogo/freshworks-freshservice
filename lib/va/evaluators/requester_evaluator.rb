# frozen_string_literal: true

module Va
  module Evaluators
    class RequesterEvaluator < ObjectEvaluatorBase
      include Workflow::Evaluators::Helpers
      include CommonObjectEvaluatorMixin

      # Usage :
      # evaluator = Va::Evaluators::RequesterEvaluator.new(Helpdesk::Ticket.last)
      # evaluator.evaluate(nil, [{"name": "id","operator": "is","parent_value": "requester_fields","value": "id"}], {})

      # Override to specify account-based fetching (default, but explicit for clarity)
      def fetch_strategy
        :account
      end

      # Override to specify the blueprint class for requester rendering
      def blueprint_class
        UserBlueprint
      end

      # Override to specify the full view name for requester rendering
      def full_view_name
        :workflow_requester_evaluator_view
      end
    end
  end
end
