# frozen_string_literal: true

module Va
  module Evaluators
    class GroupEvaluator < ObjectEvaluatorBase
      include Workflow::Evaluators::Helpers
      include CommonObjectEvaluatorMixin

      # Usage :
      # evaluator = Va::Evaluators::GroupEvaluator.new(Helpdesk::Ticket.last)
      # evaluator.evaluate(nil, [{"name": "id","operator": "is","value": "3"}], {})

      # Override to specify scoper-based fetching
      def fetch_strategy
        :scoper
      end

      # Override to use simple attribute extraction instead of blueprint rendering
      def use_blueprint_rendering?
        false
      end
    end
  end
end
