# frozen_string_literal: true

module Workflow
  module Evaluators
    class ReaderEvaluator < BaseEvaluator
      def filter_objects(objects, filter_condition, sort_order)
        node_value = super
        return [] if node_value.blank?
        column_name = filter_condition[:name]
        match_value = node_value.dig(*column_name.split('.'))
        match_value
      end

      def get_values(filtered_objects)
        filtered_objects
      end
    end
  end
end
