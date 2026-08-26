# frozen_string_literal: true

module Va
  module Evaluators
    class ServiceItemEvaluator < ObjectEvaluatorBase
      include Workflow::Evaluators::Helpers

      # Usage :
      # evaluator = Va::Evaluators::ServiceItemEvaluator.new(Helpdesk::Ticket.first)
      # evaluator.evaluate(nil, [{ "name": "id", "operator": "is", "parent_value": "ticket_fields", "value": "id" }], {})

      # Override to specify model-based fetching with custom scope
      def fetch_strategy
        :model
      end

      # Override to specify custom base scope with includes
      def base_scope
        Catalog::Item.all
      end

      def evaluate_model_name
        "Catalog::Item"
      end

      # Override to use simple attribute extraction instead of blueprint rendering
      def use_blueprint_rendering?
        false
      end
    end
  end
end
