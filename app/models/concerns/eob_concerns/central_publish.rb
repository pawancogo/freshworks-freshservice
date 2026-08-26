# frozen_string_literal: true
module EobConcerns
  module CentralPublish
    extend ActiveSupport::Concern

    included do
      def subject
        request_title
      end

      def dept_id
        dept_hash = initiator_data&.field_data&.find { |field_obj| field_obj['name'] == 'cf_department' }
        (dept_hash.present? && dept_hash['type'] == ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint] && dept_hash['value'].present?) ? dept_hash['value'].to_i : nil
      end

      def location_id
        location_hash = initiator_data&.field_data&.find { |field_obj| field_obj['name'] == 'cf_location' }
        (location_hash.present? && location_hash['type'] == ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint] && location_hash['value'].present?) ? location_hash['value'].to_i : nil
      end

      def disp_id
        display_id.to_s
      end

      def closure_time_in_bhrs
        return if closed_at.blank?
        calculate_time_in_bhrs_eob(created_at, closed_at, self)
      end

      def closure_time_in_chrs
        return if closed_at.blank?
        closed_at - created_at
      end

      private

      def push_to_central_v2?
        true
      end

      def push_to_central_v2(params = collect_properties_v2)
        unless destroyed?
          action_time = event_info(central_v2_operation)
          params[:event_info].merge!(action_time)
        end
        super(params)
      end

      def event_info(event_name)
        lifecycle_hash = (event_name == :create) ? default_lifecycle_properties : eob_request_lifecycle
        lifecycle_hash || {}
      end

      def default_lifecycle_properties
        {
          action_time_in_bhrs: 0,
          action_time_in_chrs: 0
        }
      end

      def eob_request_lifecycle
        return default_lifecycle_properties unless previous_changes.key?(:status_changed_at)
        status_last_changed_at = previous_changes[:status_changed_at][0]
        {
          action_time_in_bhrs: calculate_time_in_bhrs_eob(status_last_changed_at, status_changed_at, self),
          action_time_in_chrs: status_changed_at - status_last_changed_at
        }
      end

      def construct_field_value_hash_util(field_data, field_value_hash)
        field_data.each do |field_obj|
          if field_obj['name'].start_with?('msf_')
            calculate_msf_field_value_hash(field_obj, field_value_hash)
          else
            field_value_hash[field_obj['id']] = cast_value_by_type(field_obj)
          end
          construct_field_value_hash_util(field_obj['options_meta'], field_value_hash) if field_obj['options'] == 'dependent' || field_obj['options'] == 'dynamic'
        end
      end

      def calculate_msf_field_value_hash(field_obj, field_value_hash)
        value_hash = {}
        value_hash[:ids] = field_obj['value']
        value_hash[:value] = field_obj['text']&.split(',')
        field_value_hash[field_obj['id']] = value_hash[:ids].zip(value_hash[:value]).map { |id, value| { id: id , value: value } } if value_hash[:ids].present?
      end

      def cast_value_by_type(field_obj)
        case field_obj['type']
        when ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time]
          field_obj['value']&.to_date
        when ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_number], ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_big_number], ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint]
          field_obj['value']&.to_i
        when ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_decimal]
          field_obj['value']&.to_f
        else
          field_obj['value']
        end
      end

      def custom_field_hash_util(fields, value_hash, custom_fields_payload)
        fields.each do |field_obj|
          next if field_obj.deleted || [ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text]].include?(field_obj.type)
          field_hash = {
            name: field_obj.name,
            column: field_obj.column_name,
            label: field_obj.label,
            type: field_obj.field_type,
            id: field_obj.id,
            value: value_hash[field_obj.id]
          }
          custom_fields_payload << field_hash
          custom_field_hash_util(field_obj.fields, value_hash, custom_fields_payload)
        end
      end
    end
  end
end
