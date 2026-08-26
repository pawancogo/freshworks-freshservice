# frozen_string_literal: true

module AuditLog
  module Transformers
    module FormFieldHelpers
      extend ActiveSupport::Concern

      def find_complete_field_data(field_properties, target_name)
        return find_in_array_format(field_properties, target_name) if field_properties.is_a?(Array)
        return find_in_hash_format(field_properties, target_name) if field_properties.is_a?(Hash)

        nil
      end

      def find_in_array_format(field_properties, target_name)
        field_properties.each do |field|
          f = field.with_indifferent_access
          return field if f[:name].to_s == target_name.to_s

          found = find_complete_field_data(f[:fields] || [], target_name)
          return found.is_a?(Hash) ? found.deep_symbolize_keys : found if found
        end
        nil
      end

      def find_in_hash_format(field_properties, target_name)
        field_properties.each do |key, value|
          return value if key.to_s == target_name.to_s

          found = find_in_nested_fields(value, target_name)
          return found if found
        end
        nil
      end

      def find_in_nested_fields(value, target_name)
        return nil unless value.is_a?(Hash)

        nested_fields = value[:fields] || value['fields']
        return nil if nested_fields.blank?

        find_complete_field_data(nested_fields, target_name)
      end

      def extract_field_label_from_data(field_data, field_name, use_old_value: false)
        data = field_data.with_indifferent_access
        label = extract_label_value(data, use_old_value)
        label ||= humanize_field_name(field_name)
        humanize_label_if_needed(label)
      end

      def extract_label_value(data, use_old_value)
        field_options = data[:field_options]&.with_indifferent_access
        content_name = field_options&.dig(:content_name)
        value = content_name.presence || data[:label]

        return extract_from_array(value, use_old_value) if value.is_a?(Array) && value.length == 2

        value
      end

      def extract_from_array(value, use_old_value)
        use_old_value ? value[0] : value[1]
      end

      def humanize_label_if_needed(label)
        label&.include?('_') ? humanize_field_name(label) : label
      end

      def field_deletion?(field_data)
        return false unless field_data.is_a?(Hash)

        top_level_values = field_data.reject { |_k, v| v.is_a?(Hash) }
        return false if top_level_values.empty?

        array_values = top_level_values.values.select { |v| v.is_a?(Array) && v.length == 2 }
        return false if array_values.empty?

        null_endings = array_values.count { |v| v[1].nil? }
        total_arrays = array_values.length

        total_arrays > 0 && null_endings > (total_arrays / 2)
      end

      def field_addition?(field_data)
        return false unless field_data.is_a?(Hash)
        return false if field_data.empty?

        top_level_values = field_data.reject { |_k, v| v.is_a?(Hash) }
        return true if top_level_values.empty?

        top_level_values.values.all? do |v|
          !v.is_a?(Array) || (v.is_a?(Array) && v.length == 2 && v[0].nil? && !v[1].nil?)
        end
      end

      def field_modification?(field_data)
        return false unless field_data.is_a?(Hash)

        change_arrays?(field_data) || nested_changes?(field_data) || field_options_modifications?(field_data)
      end

      def change_arrays?(field_data)
        top_level_values = field_data.reject { |_k, v| v.is_a?(Hash) }
        top_level_values.values.any? do |v|
          v.is_a?(Array) && v.length == 2 && v[0] != v[1] && v.none?(&:nil?)
        end
      end

      def nested_changes?(field_data)
        field_data.values.any? { |v| v.is_a?(Hash) }
      end

      def field_options_modifications?(field_data)
        field_options_conditions?(field_data[:field_options] || field_data['field_options'])
      end

      def process_field_modification_common(humanized_changes, field_name, field_data, field_properties, form_type: :initiator)
        field_data = field_data.with_indifferent_access
        complete_field_data = find_complete_field_data(field_properties, field_name)
        return unless complete_field_data

        add_modification_message(humanized_changes, field_data, field_name)
        process_property_changes(humanized_changes, field_data, complete_field_data, form_type)
        process_field_options_if_present(humanized_changes, field_data)
      end

      def add_modification_message(humanized_changes, field_data, field_name)
        field_label = extract_field_label_from_data(field_data, field_name)
        humanized_changes << [I18n.t('journey_activities.updated_field', field_name: field_label)]
      end

      def process_property_changes(humanized_changes, field_data, complete_field_data, form_type)
        if form_type == :activity
          process_activity_property_changes(humanized_changes, field_data)
        else
          process_journey_property_changes(humanized_changes, field_data, complete_field_data)
        end
      end

      def process_activity_property_changes(humanized_changes, field_data)
        field_data.each do |property, values|
          next unless valid_property_change?(values)

          process_single_field_property(humanized_changes, property.to_s, values[1])
        end
      end

      def process_journey_property_changes(humanized_changes, field_data, complete_field_data)
        field_data.each do |property, values|
          next unless valid_property_change?(values)

          process_field_property_change_common(humanized_changes, property, values[0], values[1], complete_field_data)
        end
      end

      def valid_property_change?(values)
        values.is_a?(Array) && values.length == 2 && values[0] != values[1]
      end

      def process_field_options_if_present(humanized_changes, field_data)
        field_options = field_data[:field_options] || field_data['field_options']
        process_common_field_options_update(humanized_changes, field_options) if field_options.present?
      end

      def process_field_property_change_common(humanized_changes, property, old_value, new_value, complete_field_data)
        case property.to_s
        when TransformerConstants::FIELD_PROPERTY_LABEL
          type = get_field_type_from_field_data(complete_field_data)
          if type == TransformerConstants::CUSTOM_RICH_TEXT
            property_set_message(humanized_changes, 'Content', html_escape(new_value))
          else
            humanized_changes << [I18n.t('journey_activities.set_field_label', label: new_value)]
          end
        when TransformerConstants::FIELD_PROPERTY_REQUIRED
          add_required_message(humanized_changes, new_value)
        when TransformerConstants::FIELD_PROPERTY_PLACEHOLDER
          add_placeholder_message(humanized_changes, new_value)
        when TransformerConstants::FIELD_PROPERTY_HINT
          humanized_changes << [I18n.t('journey_activities.set_hint', hint: new_value)] if new_value.present?
        end
      end

      def humanize_field_name(field_name)
        return field_name if field_name.blank?
        field_name.to_s.gsub(/^cf_/, '').tr('_', ' ').humanize
      end
    end
  end
end
