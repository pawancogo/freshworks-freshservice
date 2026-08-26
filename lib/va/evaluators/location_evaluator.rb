# frozen_string_literal: true

module Va
  module Evaluators
    class LocationEvaluator < ObjectEvaluatorBase
      include Workflow::Evaluators::Helpers
      include CommonObjectEvaluatorMixin

      # Usage:
      # evaluator = Va::Evaluators::LocationEvaluator.new(Helpdesk::Ticket.last)
      # evaluator.evaluate(nil, [{"name": "id", "operator": "is", "parent_value": "requester_fields", "value": "location", "lookup_type": "locations"}], {})

      # Override to specify model-based fetching
      def fetch_strategy
        :model
      end

      # Override to use simple attribute extraction instead of blueprint rendering
      def use_blueprint_rendering?
        false
      end
    end
  end
end
