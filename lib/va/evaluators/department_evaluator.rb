# frozen_string_literal: true

module Va
  module Evaluators
    class DepartmentEvaluator < ObjectEvaluatorBase
      include Workflow::Evaluators::Helpers
      include CommonObjectEvaluatorMixin

      # Usage :
      # evaluator = Va::Evaluators::DepartmentEvaluator.new(Helpdesk::Ticket.last)
      # evaluator.evaluate(nil, [{"name": "id","operator": "is","parent_value": "ticket_fields","value": "department_id"}], {})
      # evaluator.evaluate(nil, [{"name": "head_id","operator": "is","parent_value": "ticket_fields","value": "wf_department_head"}], {})

      # Override to specify scoper-based fetching
      def fetch_strategy
        :scoper
      end

      # Override to specify custom attributes for department extraction
      def simple_attributes
        [:id, :name, :head_id]
      end

      # Override to use simple attribute extraction instead of blueprint rendering
      def use_blueprint_rendering?
        false
      end
    end
  end
end
