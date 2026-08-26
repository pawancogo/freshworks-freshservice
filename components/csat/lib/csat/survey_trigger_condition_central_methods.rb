# frozen_string_literal: true
module Csat
  module SurveyTriggerConditionCentralMethods
    include Itil::WorkflowConditionCentralMethods
    include TriggerConditionProcessor

    def process_config_changes(params, config_keys)
      changes = {}
      old_config = params.dig(:config, 0)
      new_config = params.dig(:config, 1)

      modify_schedule_config(old_config, new_config)
      modify_condition_config(old_config)

      config_keys.each do |key|
        process_condition_changes(params[:config]) and next if key == 'condition_data'
        process_config_key(changes, old_config, new_config, key)
      end
      @central_changes.merge!(changes)
    end

    def process_config_key(changes, old_config, new_config, key)
      old_value = old_config[key] if old_config
      new_value = new_config[key] if new_config

      return if old_value == new_value || (new_value.blank? && old_value.blank?)

      return process_trigger_config_hash_changes(old_value, new_value, changes, key) if old_value.is_a?(Hash) && new_value.is_a?(Hash)
      changes[key.to_sym] = [old_value, new_value]
    end

    def get_field_name(condition_name, changes) # Overriden method from workflow condition central methods
      changes[:multilevel_label]
    end

    def process_trigger_config_hash_changes(old_value, new_value, changes, key)
      changes[key.to_sym] = [old_value, nil] and return if new_value.blank? # if new_value is not present pass nil to central_changes.
      changes[key.to_sym] = [nil, new_value] and return if custom_schedule_create?(key)

      changes[key.to_sym] = (old_value.keys | new_value.keys).each_with_object({}) do |sub_key, hash_changes|
        sub_old_value = old_value[sub_key]
        sub_new_value = new_value[sub_key]
        hash_changes[sub_key] = [sub_old_value, sub_new_value] if sub_old_value != sub_new_value || key == 'regulate'
      end
    end

    def custom_schedule_create?(key)
      return unless key == 'schedule'
      ( saved_change_to_trigger_type? || saved_change_to_event? ) && event == 'custom'
    end

    def modify_condition_config(old_config)
      return unless old_config
      old_config['condition_data'] = {} if saved_change_to_audience?
    end

    def process_condition_changes(config_changes)
      condition_hash = build_condition_hash(config_changes)
      condition_hash_changes = build_condition_changes(condition_hash)
      @central_changes[:condition] = condition_hash_changes if condition_hash_changes.present?
    end

    def build_condition_changes(node_changes)
      return {} if node_changes[0].nil? && node_changes[1].nil?
      super
    end

    def build_condition_hash(config_changes)
      config_changes[0] = nil if saved_change_to_trigger_type? # clearing old config changes if trigger type is changed.

      config_changes.map do |config|
        next if config.nil? || !config.key?('condition_data') || config['condition_data'].blank?
        condition_key = config['condition_data'].keys.first
        next unless condition_key
        { condition_key.to_sym => config['condition_data'][condition_key].map { |condition| process_condition(condition.deep_symbolize_keys) } }
      end
    end

    def process_condition(condition) # this will handle user and ticket fields
      modify_required_field_values(condition)
      if condition[:name].start_with?('cf_')
        transactional? ? handle_ticket_fields(condition) : handle_contact_fields(condition)
      else
        condition[:multilevel_label] = condition[:name]
      end
      condition[:evaluate_on] = get_evaluate_on_key
      condition[:name] = get_condition_name(condition)
      condition[:multilevel_key] = get_multilevel_key
      condition
    end

    def modify_required_field_values(condition)
      return if condition_with_operator(condition[:operator])

      case condition[:name]
      when *Constants::CATALOG_CONSTANT
        condition[:value] = condition[:value].map { |val| val[:value] }
      when 'ticket_type'
        get_ticket_type_values(condition, condition[:value])
      when 'agent', 'department'
        condition[:value] = condition[:value].is_a?(Array) ? condition[:value].map(&:to_s) : condition[:value].to_s
      when 'reporting_manager_id'
        get_reporting_manager_values(condition)
      end
    end

    def get_ticket_type_values(condition, value)
      ticket_types = Account.current.ticket_types_from_cache
      condition[:value] = if value.is_a?(Array)
        value.map { |val| ticket_types.detect { |f| f[:id] == val }.value }
      else
        ticket_types.detect { |f| f[:id] == condition[:value] }.value
      end
    end

    def get_reporting_manager_values(condition)
      condition[:value] = condition[:value].is_a?(Hash) ? condition[:value][:id].to_s : condition[:value].map { |val| val[:id].to_s }
    end

    def handle_ticket_fields(condition)
      custom_field = SurveyTriggerConditionHelper.fetch_custom_field(condition)
      return unless custom_field
      update_condition_with_custom_field(condition, custom_field)
      condition[:field_type] = 'nested_field' if condition[:field_type] == 'nested_child'
      condition[:value] = process_condition_value(condition, custom_field) unless condition_with_operator(condition[:operator])
      condition[:multilevel_label] = custom_field.label
      condition.delete(:value) if custom_field.field_type == 'custom_checkbox'
    end

    def condition_with_operator(operator)
      %w[is_empty is_not_empty].include?(operator)
    end

    def get_multilevel_key
      return +Constants::TICKET_FIELD if transactional?
      +Constants::USER_FIELD
    end

    def get_evaluate_on_key # when change module is supported, get evaluate on key based on module id for transaction flow.
      return Constants::TICKET if transactional?
      Constants::USER
    end

    # Scheduled trigger methods

    def get_condition_name(condition)
      return 'wf_requester_groups' if group_name_changed?(condition[:name])
      map_condition_name(condition[:name])
    end

    def group_name_changed?(name)
      name == 'group_ids' && scheduled? && audience == 'requesters'
    end

    def handle_contact_fields(condition)
      contact_field = fetch_contact_field(condition)
      return unless contact_field
      condition[:field_type] = contact_field.field_type
      condition[:multilevel_label] = contact_field.label
    end

    def modify_schedule_config(old_config, new_config)
      return unless old_config || new_config
      if saved_change_to_event? && event == 'custom'
        old_config['schedule'] = {} if old_config
      elsif event != 'custom'
        [old_config, new_config].each { |config| config['schedule'] = {} if config }
      end
    end
  end
end
