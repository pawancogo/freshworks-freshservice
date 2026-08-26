# frozen_string_literal: true

module Va
  module Handlers
    class Subflow < Va::Handlers::Orchestration
      include Va::FunctionalNodeHandler

      private

      def selected(evaluate_on_value)
        sanitize_boolean_data(evaluation_value(evaluate_on_value))
      end

      def not_selected(evaluate_on_value)
        !selected(evaluate_on_value)
      end

      def sanitize_boolean_data(evaluate_on_value)
        evaluate_on_value.is_a?(String) ? evaluate_on_value.to_bool : evaluate_on_value
      end
    end
  end
end
