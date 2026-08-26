# frozen_string_literal: true
require 'set'

module Va
  module Evaluators
    class CustomObjectEvaluator < ObjectEvaluatorBase
      include Workflow::RangeQueryHelper
      include Itil::BusinessObject::Helpers
      include Workflow::Evaluators::Helpers

      # Usage :
      # evaluator = Va::Evaluators::CustomObjectEvaluator.new(Helpdesk::Ticket.last)
      # evaluator.evaluate([business_object_id], [{"name": "id","operator": "is","value": "field_value"}], {})

      # Override to use custom fetch logic
      def use_custom_fetch?
        true
      end

      def evaluate_model_name
        "Itil::BusinessObject"
      end

      def fetch_objects(object_ids, bo_id)
        Rails.logger.info "[CUSTOM_OBJECT_EVALUATOR] fetching objects for object_ids: #{object_ids} and bo_id: #{bo_id}"
        lego_entity = load_bo(bo_id)
        return [] if lego_entity.blank?
        lego_objects = object_ids.map do |object_id|
          lego_record = load_record_by_display_id(lego_entity.id, object_id)
          return [] if lego_record.blank?
          lego_record_data = lego_record.data.with_indifferent_access
          lego_record_data[:bo_data_source] = bo_id
          lego_record_data[:wf_evaluator_identity_field_name] = identity_field_name(lego_entity)
          lego_record_data[:bo_data_source_type] = Itil::BusinessObject::BoConstants::LOOKUP_ID_BY_NAME[:custom_object]
          lego_record_data
        end
        Rails.logger.info "[CUSTOM_OBJECT_EVALUATOR] fetched objects: #{lego_objects}"
        lego_objects
      end

      def fetch_records_using_identity_field_values(bo_id, lookup_values)
        Rails.logger.info "[CUSTOM_OBJECT_EVALUATOR] fetching objects for bo_id: #{bo_id} and lookup_values: #{lookup_values}"
        lego_entity = load_bo(bo_id)
        return [] if lego_entity.blank?
        lego_objects = lookup_values.map do |lookup_value|
          lego_record = load_record_by_identity_field_value(lego_entity, lookup_value)
          return [] if lego_record.blank?
          lego_record_data = lego_record.data.with_indifferent_access
          lego_record_data[:bo_data_source] = bo_id
          lego_record_data[:wf_evaluator_identity_field_name] = identity_field_name(lego_entity)
          lego_record_data[:bo_data_source_type] = Itil::BusinessObject::BoConstants::LOOKUP_ID_BY_NAME[:custom_object]
          lego_record_data
        end
        Rails.logger.info "[CUSTOM_OBJECT_EVALUATOR] fetched objects: #{lego_objects}"
        lego_objects
      end

      # Extracts values from filtered lego objects.
      # @param filtered_objects [Array<Hash>] Array of filtered lego object hashes.
      # @param projection_strategy [Symbol, String] The projection strategy (not used for Lego entities)
      # @return [Array<Hash>] Array of extracted values with indifferent access.
      def get_values(filtered_objects, projection_strategy = :full)
        Rails.logger.info "[CUSTOM_OBJECT_EVALUATOR] getting values for filtered_objects: #{filtered_objects.inspect} and projection_strategy: #{projection_strategy}"
        return [] if filtered_objects.blank?
        case projection_strategy
        when :custom_object_basic
          identity_field_name = filtered_objects[0][:wf_evaluator_identity_field_name]
          results = filtered_objects.map { |object| object[identity_field_name] }
        else
          # Returning the same objects as fetch itself returns the expected data
          results = filtered_objects
        end
        Rails.logger.info "[CUSTOM_OBJECT_EVALUATOR] results: #{results}"
        results
      end

      def identity_field_name(lego_entity)
        lego_entity.form_options['fs_identity_fields']&.to_sym
      end
    end
  end
end
