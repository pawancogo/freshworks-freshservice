# frozen_string_literal: true

module Csat
  module TriggerConditionProcessor
    private

    def process_condition_data(condition_data)
      match_type = condition_data.keys.first.to_sym # Either :all or :any
      conditions_array = condition_data[match_type]

      # For :all, return false if any condition has nil name
      return false if match_type == :all && conditions_array.any? { |condition| condition[:name].nil? }

      # For :any, filter out conditions with nil name
      conditions_array = conditions_array.reject { |condition| condition[:name].nil? } if match_type == :any

      conditions = conditions_array.map do |condition|
        process_condition(condition)
      end
      return false if match_type == :all && conditions.any?(&:nil?) # nil condition indicates custom field was deleted after trigger configuration.

      conditions.compact!

      return false if conditions.empty?
      RuleEngine::NestedCondition.new(ticket, match_type).process_block(conditions)
    end

    def process_event_matching(survey_trigger)
      event = map_event_names(survey_trigger.event)
      va_rule = RuleEngine::Event.new(event.deep_symbolize_keys, Csat::Constants::MODULE_TYPES.key(Csat::Constants::MODULE_TYPES[:ticket]))
      va_rule.event_matches?(changes.deep_symbolize_keys, ticket)
    end

    def map_event_names(event)
      event['name'] = map_condition_name(event['name'])
      if 'ticket_type'.eql?(event['name'])
        event['from'] = ticket_type_picklist_values.detect { |picklist| picklist.id == event['from'] }.value || event['from']
        event['to'] = ticket_type_picklist_values.detect { |picklist| picklist.id == event['to'] }.value || event['to']
      end
      if 'cf_major_incident_type'.eql?(event['name'])
        mi_type_field = SurveyTriggerConditionHelper.fetch_custom_field(event.deep_symbolize_keys)
        mi_col_name = mi_type_field&.prefered_col_name
        event['name'] = mi_col_name if mi_col_name.present?
      end
      event
    end

    def process_condition(condition)
      if condition[:name].start_with?('cf_')
        custom_field = SurveyTriggerConditionHelper.fetch_custom_field(condition)
        return unless custom_field
        update_condition_with_custom_field(condition, custom_field)
      end

      condition[:value] = process_condition_value(condition, custom_field)
      condition[:name] = map_condition_name(condition[:name])
      condition.merge!(evaluate_on: Constants::MODULE_TYPES.key(Constants::MODULE_TYPES[:ticket]).to_s)
    end

    def update_condition_with_custom_field(condition, custom_field)
      condition[:name] = custom_field[:prefered_ff_col] || custom_field.name
      condition[:field_type] = custom_field[:field_type] || custom_field.field_type

      case condition[:field_type]
      when 'custom_number', 'custom_decimal', 'custom_text', 'custom_paragraph', 'custom_dropdown', 'nested_field', 'nested_child'
        process_field(condition, custom_field)
      when 'custom_lookup'
        process_lookup_field(condition, custom_field)
      when 'custom_multi_lookup'
        process_multi_lookup_field(condition, custom_field)
      when 'custom_multi_select_dropdown'
        condition[:getter] = 'multi_select_fields'
      when 'custom_checkbox'
        condition[:name] = custom_field.name
        condition[:operator] = condition[:value]
      end
    end

    def process_field(condition, custom_field)
      condition[:name] = custom_field.name
    end

    def process_lookup_field(condition, custom_field)
      condition.merge!(
        getter: 'lookup_fields',
        data_source: LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[
          custom_field[:field_options]['data_source'].to_i
        ].to_s
      )
    end

    def process_multi_lookup_field(condition, custom_field)
      data_source = custom_field[:field_options]['data_source']
      condition.merge!(
        getter: 'multi_select_fields',
        data_source: data_source.starts_with?('bo_') ? data_source : LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[data_source.to_i].to_s
      )
    end

    def process_condition_value(condition, custom_field)
      # Process ticket type values based on the operator
      process_ticket_type_value(condition) if condition[:name] == 'ticket_type' && condition[:value]

      # Handle custom field value mapping for dropdown fields
      condition[:value] = map_custom_field_values(condition[:value], custom_field.choices_hash) if custom_field&.field_type == 'custom_multi_select_dropdown'

      # Normalize condition value to IDs
      normalize_condition_value(condition[:name], condition[:value])
    end

    def process_ticket_type_value(condition)
      case condition[:operator]
      when 'is', 'is_not'
        condition[:value] = ticket_type_picklist_values.detect { |picklist| picklist.id == condition[:value] }.value
      when 'includes', 'does_not_include'
        condition[:value] = condition[:value].map { |type_id| ticket_type_picklist_values.detect { |picklist| picklist.id == type_id }.value }
      end
    end

    def map_custom_field_values(value, choices_hash)
      return value if choices_hash.blank? || value.blank?

      value.map { |val| choices_hash.key(val).to_s }.compact
    end

    def normalize_condition_value(name, value)
      return normalize_urgency(value) if name == 'urgency'
      return normalize_array_value(value) if value.is_a?(Array)
      return value[:id].to_s if value.is_a?(Hash) && value[:id]

      value.to_s
    end

    def normalize_urgency(value)
      value.is_a?(Array) ? value.map(&:to_s) : value.to_s
    end

    def normalize_array_value(value)
      (value.all? { |v| v.is_a?(Hash) && v[:id] }) ? value.map { |v| v[:id].to_s } : value
    end

    def map_condition_name(name)
      Constants::ENTITY_NAME_TO_ID_MAPPING.fetch(name, name)
    end

    def ticket_type_picklist_values
      @ticket_type_picklist_values ||= Workspace.current.ticket_fields_from_cache.detect { |field| field.field_type.eql?('default_ticket_type') }.picklist_values
    end

    def fetch_contact_field(condition)
      Account.current.contact_form.contact_fields_from_cache.detect { |field| field.name == condition[:name] }
    end
  end
end
