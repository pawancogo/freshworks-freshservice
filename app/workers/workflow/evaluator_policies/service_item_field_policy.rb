# frozen_string_literal: true

module Workflow
  module EvaluatorPolicies
    class ServiceItemFieldPolicy < EvaluatorPolicy
      def transform_filter_data
        transformed_filter = {
          'name' => 'id',
          'operator' => 'includes',
          'parent_value' => 'service_request_fields',
          'value' => filter_data[:name],
          'item_id' => filter_data[:item_id]
        }
        return [transformed_filter]
      end

      def handle_result(result)
        flattened = result.flatten
        return [] if flattened.empty?
        flattened.filter_map do |el|
          next unless el.is_a?(Hash)
          key = el['wf_evaluator_identity_field_name']

          if key
            value = el[key.to_s]
            id = el['bo_display_id'] || value
            { 'id' => id, 'value' => value }
          else
            el
          end
        end
      end
    end
  end
end
