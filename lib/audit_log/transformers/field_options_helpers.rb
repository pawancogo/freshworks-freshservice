# frozen_string_literal: true

module AuditLog
  module Transformers
    module FieldOptionsHelpers
      extend ActiveSupport::Concern

      def process_common_field_options_update(humanized_changes, field_options)
        return if field_options.blank?

        field_options_data = field_options.with_indifferent_access
        process_conditions_from_field_options(humanized_changes, field_options_data)
        process_field_options_update_keys(humanized_changes, field_options_data)
      end

      def process_conditions_from_field_options(humanized_changes, normalized_changes)
        conditions_data = normalized_changes[:conditions] || normalized_changes['conditions']
        return if conditions_data.blank?

        conditions_data = conditions_data[1] if conditions_data.is_a?(Array) && conditions_data.length == 2
        process_field_options_conditions(humanized_changes, conditions_data) if conditions_data.present?
      end

      def process_field_options_update_keys(humanized_changes, field_options_data)
        field_options_data.slice(*TransformerConstants::FIELD_OPTIONS_KEYS).each do |key, values|
          next unless values.is_a?(Array) && values.length == 2
          next if key.to_s == TransformerConstants::FIELD_PROPERTY_CONDITIONS

          old_value, new_value = values
          process_single_field_option_update(humanized_changes, key, old_value, new_value)
        end
      end

      def process_single_field_option_update(humanized_changes, key, old_value, new_value)
        case key.to_s
        when TransformerConstants::FIELD_PROPERTY_DATA_SOURCE
          add_data_source_change_message(humanized_changes, old_value, new_value)
        when TransformerConstants::FIELD_PROPERTY_CONTENT_NAME
          add_label_change_message_all(humanized_changes, old_value, new_value, {})
        else
          field_name = humanize_field_option_name(key)
          add_generic_property_change(humanized_changes, field_name, old_value, new_value)
        end
      end

      def process_field_options_conditions(humanized_changes, conditions_data)
        return if conditions_data.blank?
        return unless conditions_data.is_a?(Hash)
        conditions_data = conditions_data.with_indifferent_access

        added_conditions = conditions_data[:added]
        process_conditions_by_requester_and_agent(humanized_changes, added_conditions, 'journey_activities.set_condition') if added_conditions.present?

        removed_conditions = conditions_data[:removed]
        process_conditions_by_requester_and_agent(humanized_changes, removed_conditions, 'journey_activities.removed_condition') if removed_conditions.present?

        modified_conditions = conditions_data[:modified]
        process_modified_conditions_by_requester_and_agent(humanized_changes, modified_conditions) if modified_conditions.present?
      end

      def process_conditions_by_requester_and_agent(humanized_changes, conditions_hash, translation_key)
        conditions_hash = conditions_hash.with_indifferent_access

        all_conditions = []
        all_conditions.concat(conditions_hash[:requester]) if conditions_hash[:requester].present? && conditions_hash[:requester].is_a?(Array)
        all_conditions.concat(conditions_hash[:agent]) if conditions_hash[:agent].present? && conditions_hash[:agent].is_a?(Array)

        process_field_options_conditions_by_type(humanized_changes, all_conditions, translation_key)
      end

      def process_modified_conditions_by_requester_and_agent(humanized_changes, modified_conditions)
        modified_conditions = modified_conditions.with_indifferent_access

        all_removed = []
        all_added = []

        [:requester, :agent].each do |type|
          type_data = modified_conditions[type]
          next unless type_data.is_a?(Hash)

          type_data = type_data.with_indifferent_access
          all_removed.concat(type_data[:removed]) if type_data[:removed].present? && type_data[:removed].is_a?(Array)
          all_added.concat(type_data[:added]) if type_data[:added].present? && type_data[:added].is_a?(Array)
        end

        process_matched_modified_conditions(humanized_changes, all_removed, all_added)

        return unless all_removed.present? || all_added.present?
        transformer_name = self.class.name.demodulize
        Rails.logger.error "#{transformer_name}: Unmatched modified conditions detected. Removed: #{all_removed.length}, Added: #{all_added.length}. " \
                          "These should be in 'added' or 'removed' sections instead of 'modified'. " \
                          "Unmatched removed: #{all_removed.inspect}, Unmatched added: #{all_added.inspect}"
      end

      def process_matched_modified_conditions(humanized_changes, all_removed, all_added)
        return unless all_removed.present? && all_added.present?

        removed_by_name = all_removed.group_by { |c| c[:name] }
        added_by_name = all_added.group_by { |c| c[:name] }
        common_names = removed_by_name.keys & added_by_name.keys
        seen_condition_pairs = Set.new

        common_names.each do |field_name|
          process_matched_conditions_for_field(
            humanized_changes,
            removed_by_name[field_name],
            added_by_name[field_name],
            all_removed,
            all_added,
            seen_condition_pairs
          )
        end
      end

      def process_matched_conditions_for_field(humanized_changes, removed_list, added_list, all_removed, all_added, seen_condition_pairs)
        min_count = [removed_list.length, added_list.length].min

        min_count.times do |i|
          removed_condition = removed_list[i]
          added_condition = added_list[i]

          old_text = format_field_options_condition_text(removed_condition)
          new_text = format_field_options_condition_text(added_condition)

          next unless valid_field_options_condition_pair?(old_text, new_text, seen_condition_pairs)

          condition_pair_key = "#{old_text} -> #{new_text}"
          seen_condition_pairs.add(condition_pair_key)
          humanized_changes << [I18n.t('journey_activities.modified_condition', old_condition: old_text, new_condition: new_text)]
          all_removed.delete(removed_condition)
          all_added.delete(added_condition)
        end
      end

      def valid_field_options_condition_pair?(old_text, new_text, seen_condition_pairs)
        return false if old_text.nil? || new_text.nil?
        return false if old_text == get_none_value || new_text == get_none_value
        return false if old_text == new_text

        condition_pair_key = "#{old_text} -> #{new_text}"
        return false if seen_condition_pairs.include?(condition_pair_key)

        true
      end

      def process_field_options_conditions_by_type(humanized_changes, conditions_array, translation_key)
        return unless conditions_array.is_a?(Array)

        seen_conditions = Set.new

        conditions_array.each do |condition|
          next unless condition.is_a?(Hash)

          condition_text = format_field_options_condition_text(condition)
          next if condition_text == get_none_value
          next if seen_conditions.include?(condition_text)

          seen_conditions.add(condition_text)
          humanized_changes << [I18n.t(translation_key, condition: condition_text)]
        end
      end

      def format_field_options_condition_text(condition)
        return condition if condition.is_a?(String)
        return nil unless condition.present? && condition.is_a?(Hash)

        condition = condition.with_indifferent_access

        field_label = condition[:field_label] || condition[:field_name] || condition[:name]
        field_label = format_field_name(field_label) if field_label.present?
        return nil if field_label.blank?

        value = resolve_field_options_condition_value(condition)
        return nil if value.blank?

        "#{field_label} is #{format_condition_value(value)}"
      end

      def resolve_field_options_condition_value(condition)
        return condition unless condition.is_a?(Hash)

        condition = condition.with_indifferent_access
        value = condition[:value]
        return value if value.blank?

        field_name = condition[:name]
        if field_name.present?
          resolved_value = resolve_name_from_additional_properties(value.to_s, field_name.to_s, :name)
          return resolved_value unless resolved_value == get_none_value
        end
        value
      end

      def humanize_field_option_name(key)
        key.to_s.tr('_', ' ').humanize.titleize
      end

      def field_options_conditions?(field_options)
        return false unless field_options.is_a?(Hash)

        conditions = field_options[:conditions] || field_options['conditions']
        return false if conditions.blank?

        conditions.is_a?(Hash) && (conditions[:added].present? || conditions[:removed].present? || conditions[:modified].present?)
      end

      def add_data_source_change_message(humanized_changes, old_value, new_value)
        old_present = old_value.present?
        new_present = new_value.present?

        case [old_present, new_present]
        when [false, true] # Set new value (None → Value)
          new_source = get_data_source_name(new_value.to_i)
          property_set_message(humanized_changes, 'data source', new_source)
        when [true, false] # Remove value (Value → None)
          old_source = get_data_source_name(old_value.to_i)
          humanized_changes << [I18n.t('journey_activities.modified_data_source',
            old_source: old_source, new_source: get_none_value)]
        when [true, true] # Modify existing value (Value1 → Value2)
          old_source = get_data_source_name(old_value.to_i)
          new_source = get_data_source_name(new_value.to_i)
          humanized_changes << [I18n.t('journey_activities.modified_data_source',
            old_source: old_source, new_source: new_source)]
        else # [false, false] # Both None (no change, skip)
          # No message needed when both values are blank
        end
      end

      def property_set_message(humanized_changes, property_name, value)
        # Use humanize_field_name if available (from FormFieldHelpers), otherwise simple humanize
        property_display_name = respond_to?(:humanize_field_name, true) ? humanize_field_name(property_name) : property_name.to_s.humanize
        humanized_changes << [I18n.t('journey_activities.set_property_value',
                                     property_name: property_display_name,
                                     value: value)]
      end

      def add_label_change_message_all(humanized_changes, old_value, new_value, field_data)
        humanized_changes << [I18n.t('journey_activities.modified_field_label',
                                      old_name: old_value || get_none_value,
                                      new_name: new_value || get_none_value)]
      end

      def add_generic_property_change(humanized_changes, field_name, old_value, new_value)
        # Use correct translation key: modified_property_value (not modified_field_property)
        property_name = field_name.to_s.humanize.downcase
        humanized_changes << [I18n.t('journey_activities.modified_property_value',
          property_name: property_name,
          old_value: old_value || get_none_value,
          new_value: new_value || get_none_value)]
      end
    end
  end
end
