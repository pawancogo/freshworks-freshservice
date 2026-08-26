# frozen_string_literal: true

module Channel
  module Internal
    class ReaderEvaluatorController < ApiApplicationController
      include InternalServicesConcern
      include ::Va::WfAutomationDefinition
      include ::Itil::BusinessObject::Helpers
      include ::Workflow::ControllerMethods

      skip_before_action :load_object
      before_action :validate_params, except: :reader_metadata

      def reader_metadata
        @response_data = fetch_reader_fields(params[:bo_ids])
        render '/response'
      end

      def reader_preview
        @response_data = fetch_preview_data
        render '/response'
      end

      def evaluate_reader
        @response_data = preview_result_data
        render '/response'
      end

      private

      def fetch_preview_data
        evaluate_type = params[:evaluate_type]
        if evaluate_type.eql?('custom_objects')
          preview_co_data
        else
          {}
        end
      end

      def preview_co_data
        put_placeholder_value(preview_result_data, params[:evaluate_on].to_i)
      end

      def put_placeholder_value(data, bo_id)
        reader_fields(bo_id).first.each_with_object({}) do |a_f, result|
          result[a_f[:placeholder_value]] = data[a_f[:placeholder_name].to_sym]
        end
      end

      def preview_result_data
        query = {}
        @lego_field_hash, field_hash, lego_entity, lego_entity_data = field_hash(params[:evaluate_on].to_i)
        return nil if lego_entity.blank?
        params[:all].each do |condition|
          next unless condition[:name].in?(field_hash)
          process_condition(condition, field_hash, query)
        end
        execute_query(lego_entity, query, lego_entity_data, field_hash)
      end

      def process_condition(condition, field_hash, query)
        if condition[:value].present? && field_hash[condition[:name]] == FIELD_TYPES[:number]
          query[condition[:name]] = condition[:value].to_i
        elsif condition[:nested_rules].present?
          handle_nested_rules(condition, field_hash, query)
        else
          query[condition[:name]] = condition[:value]&.to_s
        end
      end

      def handle_nested_rules(condition, field_hash, query)
        condition[:nested_rules] = transform_nested_rules(condition[:nested_rules])
        query.merge!(filter_nested_query(condition, field_hash[condition[:name]], query))
      end

      def transform_nested_rules(nested_rules)
        nested_rules.map { |rule| rule.transform_keys { |key| key.to_i } }
      end

      def execute_query(lego_entity, query, lego_entity_data, field_hash)
        change_reader_query(lego_entity_data, query)
        lego_record = Lego::LegoRecord.where(lego_entity, query, { 'sort_field': params[:sort_by], 'sort_order': params[:order_by] })
        data = lego_record.data.present? ? lego_record.data.first.data : lego_record.data
        return {} if data.blank?
        field_value(data, lego_entity_data, field_hash)
      end

      def validate_params
        unprocessable_entity_response if params[:all].blank?
      end

      def unprocessable_entity_response
        @response_data = { error: true, message: 'Missing required parameters: all' }.to_json
        render '/response', status: :unprocessable_entity
      end
    end
  end
end
