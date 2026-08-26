# frozen_string_literal: true

module Csat
  module SurveyTriggerCentralMethods
    include TriggerConditionProcessor

    def process_channel_changes(channel_changes)
      channel_hash_changes = {}
      channel_changes[0] = {} if saved_change_to_trigger_type? || saved_change_to_survey_id?
      old_channel = channel_changes[0] || {}
      new_channel = channel_changes[1] || {}

      while old_channel.present? && new_channel.present?
        channel_type = old_channel.dig(0, 'type') || new_channel.dig(0, 'type')
        changes = if old_channel.dig(0, 'type') == new_channel.dig(0, 'type')
          compare_channel_hash(old_channel.shift, new_channel.shift)
        else
          compare_channel_hash(old_channel.shift, {})
        end
        channel_hash_changes[channel_type] = changes if changes.present?
      end

      channel_hash_changes.merge!(get_remaining_channels(old_channel, :old))
      channel_hash_changes.merge!(get_remaining_channels(new_channel, :new))
      @central_changes[:channels] = channel_hash_changes
    end

    def get_remaining_channels(channels, type)
      channels.each_with_object({}) do |field, changes_hash|
        changes_hash[field['type']] = (type == :old) ? compare_channel_hash(field, {}) : compare_channel_hash({}, field)
      end
    end

    def compare_channel_hash(old_hash, new_hash)
      (old_hash.keys | new_hash.keys).each_with_object({}) do |key, changes|
        old_value = old_hash[key]
        new_value = new_hash[key]
        changes[key] = [old_value, new_value] if old_value != new_value
      end
    end

    def process_event_changes(event_changes)
      event_changes[0] = {} if saved_change_to_trigger_type?

      old_event = transform_event_to_hash(event_changes[0])
      new_event = transform_event_to_hash(event_changes[1])

      [old_event, new_event].each do |event|
        event['name'] = map_condition_name(event['name']) if event['name']
        event['from'] = event['from'].to_s if event['from'].is_a?(Integer)
        event['to'] = event['to'].to_s if event['to'].is_a?(Integer)
        event['name'].eql?('ticket_type') ? modify_ticket_type_field(event) : modify_field_start_with_cf(event)
      end

      @central_changes[:event] = compare_fields_by_position([old_event.deep_symbolize_keys], [new_event.deep_symbolize_keys])
    end

    def transform_event_to_hash(event)
      return { 'name' => event } if event.is_a?(String)
      event || {}
    end

    def modify_ticket_type_field(event)
      ticket_types = Account.current.ticket_types_from_cache.to_h { |f| [f[:id], f[:value]] }
      event['from'] = ticket_types[event['from'].to_i] if event['from'] != '--'
      event['to'] = ticket_types[event['to'].to_i] if event['to'] != '--'
    end

    def modify_field_start_with_cf(event)
      return unless event['name']&.start_with?('cf_')
      event['name'] = event['name'].gsub(/^cf_/, '')
    end

    # overriden methods from workflow central module

    def compare_field_values(old_event, new_event, position)
      return if old_event.blank? && new_event.blank?
      super(old_event, new_event, position)
    end

    def get_status_for_module(field_value, type = :ticket)
      super(field_value, type)
    end

    def process_audience_changes(audience_changes)
      audience_changes.map! do |audience|
        next audience unless audience.is_a?(Array)
        audience.map! { |value| value.start_with?('cf') ? SurveyTriggerConditionHelper.fetch_custom_field({ name: value })&.label : value }
      end
    end
  end
end
