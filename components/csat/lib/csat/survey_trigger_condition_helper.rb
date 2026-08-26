# frozen_string_literal: true

module Csat
  module SurveyTriggerConditionHelper
    def self.custom_field_name(field_name)
      return field_name unless field_name.start_with?('cf_')
      "#{field_name.gsub(/^cf_/, '')}_#{::Account.current.id}"
    end

    def self.fetch_custom_field(condition)
      ::Workspace.current.memoized_all_ticket_fields_by_name[custom_field_name(condition[:name])]
    end

    def resolve_conditions_in_groups(condition_data)
      condition_data.each do |_group_key, conditions|
        next unless conditions.is_a?(::Array)
        resolve_conditions_in_array(conditions)
      end
    end

    def resolve_conditions_in_array(conditions)
      conditions.each do |condition|
        next unless valid_condition_for_resolution?(condition)
        resolve_condition_values(condition)
      end
    end

    def valid_condition_for_resolution?(condition)
      return unless condition.is_a?(::Hash)
      value = condition['value']
      value.is_a?(::Hash) || (value.is_a?(::Array) && value.all? { |v| v.is_a?(::Hash) })
    end

    def resolve_condition_values(condition)
      return unless transactional? || (scheduled? && user_lookup_field?(condition['name']))
      resolve_lookup_field_values(condition)
    end

    def user_lookup_field?(field_name)
      ::Csat::Constants::SCH_TRIGGER_LOOKUP_FIELDS.include?(field_name)
    end

    def resolve_lookup_field_values(condition)
      field_name = condition['name']
      values = condition['value'].is_a?(::Array) ? condition['value'] : [condition['value']]
      values.each do |value|
        next unless value.is_a?(::Hash) && value.key?('id')
        resolved_value = scheduled? ? resolve_user_lookup_value(field_name, value['id']) : resolve_lookup_value_by_field(field_name, value)
        value.merge!(resolved_value) if resolved_value
      end
    end

    def resolve_lookup_value_by_field(field_name, value)
      return unless value['id']

      return resolve_workspace_value(value['id']) if field_name.eql?('workspace_id') # this is possible when client is selected in msp global trigger.

      custom_field = ::Workspace.current.memoized_all_ticket_fields_by_name[::Csat::SurveyTriggerConditionHelper.custom_field_name(field_name)]
      return unless custom_field

      data_source =
        if custom_field.field_type == 'default_department'
          ::LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:departments]
        else
          custom_field.field_options&.dig('data_source')
        end
      return unless data_source

      # Extract business object ID if data_source is a string like "bo_1000023178"
      data_source_id = data_source.to_s.start_with?('bo_') ? data_source.split('_').last.to_i : data_source.to_i
      value_from_data_source_id(data_source_id, value['id'])
    end
  end
end
