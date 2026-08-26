# frozen_string_literal: true

module Workflow
  module EvaluatorPolicies
    class EvaluatorPolicy
      attr_reader :evaluate_on, :filter_data

      def initialize(evaluate_on:, filter_data:)
        @evaluate_on = evaluate_on
        @filter_data = filter_data
      end

      def transform_filter_data
        filter_data
      end

      def handle_result(result)
        result
      end
    end
  end
end
