# frozen_string_literal: true

module Workflow
  module Evaluators
    class BaseEvaluator < ::Va::Evaluators::ObjectEvaluatorBase
      include Workflow::FunctionalDataUtil

      # Orchestrates the evaluation by fetching, filtering, and extracting values.
      # @param object_ids [Array<Integer>, nil] Array of object ids
      # @param filter_condition [Hash, Array] The filter condition
      # @param sort_order [Hash] The sort order configuration
      # @param projection_strategy [Symbol, String] The projection strategy to use
      # @return [Array] Array of final values
      def evaluate(object_ids, filter_condition, sort_order, projection_strategy = :full)
        validate_inputs!(object_ids, filter_condition, sort_order)

        # Fetch objects with database-level projection
        objects = fetch_objects(object_ids)
        Rails.logger.info "Object at base #{objects}"
        return [] if objects.blank?

        # Filter objects (projection is already applied)
        filtered_objects = filter_objects(objects, filter_condition, sort_order)
        Rails.logger.info "filtered_objects at base #{filtered_objects}"
        return [] if filtered_objects.blank?
        get_values(filtered_objects)
      rescue StandardError => e
        Rails.logger.error "Evaluation failed: #{e.message}"
        Rails.logger.error e.backtrace.join("\n")
        raise EvaluationError, "Evaluation failed: #{e.message}"
      end

      def fetch_objects(_object_ids)
        retrieve_node_context(evaluate_on, variable_name: :@loop_block_meta)
      end

      def filter_objects(objects, filter_condition, sort_order)
        return [] if objects.blank?
        node_value = objects[filter_condition[:parent_value]]
        node_value || []
      end
    end
  end
end
