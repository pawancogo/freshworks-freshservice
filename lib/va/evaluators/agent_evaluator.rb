# frozen_string_literal: true

module Va
  module Evaluators
    class AgentEvaluator < ObjectEvaluatorBase
      include Workflow::Evaluators::Helpers
      include CommonObjectEvaluatorMixin

      # Usage :
      # evaluator = Va::Evaluators::AgentEvaluator.new(Helpdesk::Ticket.last)
      # evaluator.evaluate(nil, [{"name": "id","operator": "is","parent_value": "ticket_fields","value": "responder_id"}], {})

      # With projection strategy
      # evaluator = Va::Evaluators::AgentEvaluator.new(Helpdesk::Ticket.last)
      # evaluator.evaluate(nil, [{"name": "id","operator": "is","parent_value": "ticket_fields","value": "responder_id"}], {}, :agent_basic)

      # Override to specify account-based fetching (default, but explicit for clarity)
      def fetch_strategy
        :user
      end

      # Override to specify the blueprint class for agent rendering
      def blueprint_class
        UserBlueprint
      end

      # Override to specify the full view name for agent rendering
      def full_view_name
        :workflow_requester_evaluator_view
      end
    end
  end
end
