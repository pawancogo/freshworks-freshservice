# frozen_string_literal: true

class Pom::PurchaseOrder
  module PomCentralV2Methods
    extend ActiveSupport::Concern

    def collect_model_changes
      begin
        @model_changes ||= {}
        additional_data.keys.each { |key| populate_additional_model_changes(key) } if model_changes[:additional_data]
        @custom_field_changes = {}
        central_custom_fields_data if flexifield_data.previous_changes.any?
        central_custom_fields_text_data if flexifield_text.previous_changes.any?
        @model_changes['custom_fields'] = @custom_field_changes if @custom_field_changes.any?
        super()
        @central_changes.except!(:additional_data) if @central_changes[:additional_data]
      rescue => e
        NewRelic::Agent.notice_error(e)
        @central_changes = nil
      end
    end

    def populate_additional_model_changes(key)
      @model_changes[key] = [
        model_changes[:additional_data].first[key],
        additional_data[key]
      ] if model_changes[:additional_data].first[key] != model_changes[:additional_data].last[key]
    end

    def central_custom_fields_data
      flexifield_data.previous_changes.each do |key, values|
        next unless key.start_with?('cf')
        @custom_field_changes[active_fields_column_name_map[key]] = values
      end
    end

    def central_custom_fields_text_data
      flexifield_text.previous_changes['blob'].last.each do |key, new_value|
        old_value = flexifield_text.previous_changes['blob'].first.present? ? flexifield_text.previous_changes['blob'].first[key] : nil
        @custom_field_changes[active_fields_column_name_map[key]] = [ old_value, new_value ] if old_value != new_value
      end
    end

    def active_fields_column_name_map
      @fields_column_name_map ||= active_fields.each_with_object({}) { |f, h| h[f.column_name] = f.name }
    end
  end
end
