# frozen_string_literal: true

module Va
  module Evaluators
    class TicketEvaluator < ObjectEvaluatorBase
      include Workflow::Evaluators::Helpers
      include CommonObjectEvaluatorMixin

      def evaluate_object_type
        "tickets"
      end

      def blueprint_class
        Ticket::TicketBlueprint
      end

      def full_view_name
        :workflow_evaluator_view
      end

      def scoper_method
        :tickets
      end

      def json_response?
        false
      end

      def fetch_strategy
        :scoper
      end
    end
  end
end
