# frozen_string_literal: true

module Workflow
  module EvaluatorPolicies
    class AssociatedEntityPolicy < EvaluatorPolicy
      def transform_filter_data
        transformed_filter = {
          name: 'id',
          operator: 'is',
          value: entity_ids
        }
        return [transformed_filter]
      end

      private

      def entity_ids
        begin
          return evaluate_on.safe_send(filter_data[:name]).limit(Workflow::IterationStrategies::ForEach::MAX_ITERATION_COUNT).ids
        rescue => e
          Rails.logger.error("Exception while filtering the AssociatedEntityPolicy, e: #{e.inspect}")
          return []
        end
      end
    end
  end
end
