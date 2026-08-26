# frozen_string_literal: true

module Workflow
  module EvaluatorPolicies
    class TicketFieldPolicy < EvaluatorPolicy
      def transform_filter_data
        transformed_filter = {
          'name' => 'id',
          'operator' => 'includes',
          'parent_value' => 'ticket_fields',
          'value' => filter_data[:name]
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
