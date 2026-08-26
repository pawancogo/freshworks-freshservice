# frozen_string_literal: true
require_relative 'audit_log_helpers'

module AuditLog
  module Transformers
    class JourneyPhase < AuditLog::Transformers::ModuleTransformer
      include AuditLogHelpers
      IGNORE_KEYS = Set.new(COMMON_IGNORE_KEYS + %w[position activities template_phase_id]).freeze

      def initialize(entry, options = {})
        super(entry, options)
        @additional_properties = entry.dig(:content, :additional_properties)
      end

      def process_transformer_specific_create(humanized_changes)
        # Add trigger and conditions if present
        add_trigger_description(humanized_changes)
        add_conditions_description(humanized_changes)
      end

      def process_transformer_specific_update(humanized_changes, changes)
        # Process changes based on format
        process_changes(humanized_changes, changes)
      end

      def always_add_update_message?
        true # We want the base class to add the update message
      end

      def add_update_message_always(humanized_changes, object_type, object_name)
        # Add message at the beginning for phase updates
        humanized_changes.unshift([I18n.t('journey_activities.updated_phase', phase_name: object_name)])
      end

      def object_name(properties)
        properties[:name]
      end

      def object_linkable?
        true # Phases can be linked to journey's board/activities page
      end

      def transform
        transformed_data = super
        return if transformed_data.blank?
        # Get journey id from associations for frontend URL generation
        # Fallback to properties[:journey_id] if association lookup fails
        journey_id = get_journey_id_from_associations || @properties[:journey_id]
        transformed_data[:journey_id] = journey_id if journey_id
        transformed_data
      end

      private

      def ignore_keys
        IGNORE_KEYS
      end

      def should_process_direct_change?(attribute)
        attribute
        attribute = attribute.downcase

        return false if IGNORE_KEYS.include?(attribute)

        return false if attribute.end_with?('_id') && attribute != 'journey_id' && attribute != 'phase_id'

        return false if attribute == 'custom_fields'

        true
      end

      def process_attribute_change(humanized_changes, attribute, previous_val, new_val)
        case attribute
        when TransformerConstants::ATTRIBUTE_NAME
          process_simple_change(humanized_changes, previous_val, new_val, 'journey_activities.modified_phase_name',
            old_name: previous_val, new_name: new_val)
        when TransformerConstants::ATTRIBUTE_TRIGGER_ON
          process_trigger_change(humanized_changes, previous_val, new_val)
        when TransformerConstants::ATTRIBUTE_CONDITIONS_ON
          process_conditions_change(humanized_changes, previous_val, new_val)
        end
      end

      def format_trigger_description(trigger_config)
        return nil if trigger_config.blank?

        trigger_type = trigger_config[:event_type]&.to_s&.upcase

        case trigger_type
        when TransformerConstants::TRIGGER_JOURNEY_BEGINS
          I18n.t('journey_activities.set_trigger_journey_begins')
        when TransformerConstants::TRIGGER_PHASE_COMPLETION
          phase_name = get_phase_name_from_trigger(trigger_config)
          I18n.t('journey_activities.set_trigger_phase_completed', phase_name: phase_name)
        when TransformerConstants::TRIGGER_TIME_BASED
          format_time_based_trigger(trigger_config)
        end
      end

      def get_phase_name_from_trigger(trigger_config)
        phase_id = trigger_config[:phase_id]
        return trigger_config[:phase_title] if trigger_config[:phase_title].present?
        return unless @additional_properties && @additional_properties[:phases] && phase_id
        # Try to get from additional_properties
        phase_data = @additional_properties[:phases][phase_id.to_s]
        return phase_data[:name] if phase_data
        nil
      end

      def format_conditions_description(conditions_config)
        conditions = conditions_config[:conditions] || []
        operator = conditions_config[:operator]&.to_s || 'and'
        translated_operator = translate_logical_operator(operator)
        condition_strings = conditions.map { |c| format_single_condition(c) }

        (conditions.length == 1) ? condition_strings.first : condition_strings.join(" #{translated_operator} ")
      end

      def format_conditions_from_changes(changes)
        added_conditions = extract_added_conditions(changes)
        return "" if added_conditions.blank?

        operator = extract_operator(changes)
        conditions = build_conditions_list(added_conditions)
        format_conditions_text(conditions, operator)
      end

      def extract_added_conditions(changes)
        return nil unless changes.is_a?(Hash)
        changes[TransformerConstants::CHANGE_KEYS_ADDED] || changes[:added]
      end

      def extract_operator(changes)
        operator = (changes['operator'] || changes[:operator])&.last || 'and'
        translate_logical_operator(operator)
      end

      def translate_logical_operator(operator)
        return I18n.t(TransformerConstants::LOGICAL_OPERATOR_AND_TRANSLATION_KEY, default: 'AND') if operator.casecmp('and').zero?
        operator.upcase
      end

      def build_conditions_list(added_conditions)
        conditions = []
        added_conditions.each do |_form_type, fields|
          fields.each do |_field_name, operators|
            operators.each do |operator_type, condition_list|
              condition_list.each do |condition|
                condition_text = format_condition_text(condition, operator_type)
                conditions << condition_text if condition_text.present?
              end
            end
          end
        end
        conditions
      end

      def format_conditions_text(conditions, operator)
        (conditions.length == 1) ? conditions.first : conditions.join(" #{operator} ")
      end

      def process_trigger_change(humanized_changes, previous_val, new_val)
        old_trigger, new_trigger = extract_trigger_values(previous_val, new_val)
        return if handle_time_based_trigger_changes(humanized_changes, old_trigger, new_trigger)

        process_standard_trigger_change(humanized_changes, old_trigger, new_trigger)
      end

      def extract_trigger_values(previous_val, new_val)
        if previous_val.is_a?(Array) && new_val.is_a?(Array) && previous_val.length == 2 && new_val.length == 2
          [previous_val[0], new_val[0]]
        elsif new_val.is_a?(Hash) && new_val[:trigger_on].is_a?(Array) && new_val[:trigger_on].length == 2
          [new_val[:trigger_on][0], new_val[:trigger_on][1]]
        else
          [previous_val, new_val]
        end
      end

      def handle_time_based_trigger_changes(humanized_changes, old_trigger, new_trigger)
        return false unless time_based_trigger?(old_trigger, new_trigger)
        return true if process_same_time_based_trigger(humanized_changes, old_trigger, new_trigger)
        return true if process_time_value_only_trigger(humanized_changes, old_trigger, new_trigger)

        false
      end

      def time_based_trigger?(old_trigger, new_trigger)
        (old_trigger.is_a?(Hash) && old_trigger[:event_type] == TransformerConstants::TRIGGER_TIME_BASED) ||
          (new_trigger.is_a?(Hash) && new_trigger[:event_type] == TransformerConstants::TRIGGER_TIME_BASED) ||
          (new_trigger.is_a?(Hash) && new_trigger.key?(:time_value))
      end

      def process_same_time_based_trigger(humanized_changes, old_trigger, new_trigger)
        return false unless old_trigger.is_a?(Hash) && new_trigger.is_a?(Hash)
        return false unless old_trigger[:event_type] == TransformerConstants::TRIGGER_TIME_BASED && new_trigger[:event_type] == TransformerConstants::TRIGGER_TIME_BASED

        process_time_based_trigger_change(humanized_changes, old_trigger, new_trigger)
        true
      end

      def process_time_value_only_trigger(humanized_changes, old_trigger, new_trigger)
        return false unless new_trigger.is_a?(Hash) && new_trigger.key?(:time_value) && !new_trigger.key?(:event_type)

        if old_trigger.nil? || !old_trigger.is_a?(Hash) || !old_trigger.key?(:time_value)
          add_new_time_trigger(humanized_changes, new_trigger)
        else
          process_time_value_change(humanized_changes, old_trigger, new_trigger)
        end
        true
      end

      def add_new_time_trigger(humanized_changes, new_trigger)
        new_trigger_with_type = { event_type: TransformerConstants::TRIGGER_TIME_BASED, time_value: new_trigger[:time_value] }
        trigger_description = format_trigger_description(new_trigger_with_type)
        humanized_changes << [trigger_description] if trigger_description
      end

      def process_time_value_change(humanized_changes, old_trigger, new_trigger)
        old_time_data = old_trigger[:time_value] || {}
        new_time_data = new_trigger[:time_value] || {}

        old_trigger_with_type = build_time_trigger_with_value(old_time_data, new_time_data, 0)
        new_trigger_with_type = build_time_trigger_with_value(old_time_data, new_time_data, 1)

        process_time_based_trigger_change(humanized_changes, old_trigger_with_type, new_trigger_with_type)
      end

      def build_time_trigger_with_value(old_time_data, new_time_data, index)
        {
          event_type: TransformerConstants::TRIGGER_TIME_BASED,
          time_value: build_time_value_hash(old_time_data, new_time_data, index)
        }
      end

      def build_time_value_hash(old_time_data, new_time_data, index)
        TransformerConstants::TIME_VALUE_KEYS.each_with_object({}) do |key, hash|
          value = new_time_data[key]
          hash[key] = extract_array_value(value, old_time_data[key], index)
        end
      end

      def extract_array_value(new_value, old_value, index)
        if new_value.is_a?(Array) && new_value.length == 2
          new_value[index]
        else
          new_value || old_value
        end
      end

      def process_standard_trigger_change(humanized_changes, old_trigger, new_trigger)
        old_trigger_type = old_trigger[:event_type]&.to_s&.upcase
        new_trigger_type = new_trigger[:event_type]&.to_s&.upcase

        case [old_trigger_type, new_trigger_type]
        when [TransformerConstants::TRIGGER_JOURNEY_BEGINS, TransformerConstants::TRIGGER_PHASE_COMPLETION]
          add_modified_trigger_journey_begins(humanized_changes, new_trigger)
        when [TransformerConstants::TRIGGER_PHASE_COMPLETION, TransformerConstants::TRIGGER_PHASE_COMPLETION]
          add_modified_trigger_phase_completed(humanized_changes, old_trigger, new_trigger)
        when [TransformerConstants::TRIGGER_TIME_BASED, TransformerConstants::TRIGGER_PHASE_COMPLETION]
          add_modified_trigger_from_time_to_phase(humanized_changes, old_trigger, new_trigger)
        when [TransformerConstants::TRIGGER_PHASE_COMPLETION, TransformerConstants::TRIGGER_TIME_BASED]
          add_modified_trigger_from_phase_to_time(humanized_changes, old_trigger, new_trigger)
        else
          add_generic_trigger_change(humanized_changes, old_trigger, new_trigger)
        end
      end

      def add_modified_trigger_journey_begins(humanized_changes, new_trigger)
        phase_name = get_phase_name_from_trigger(new_trigger)
        humanized_changes << [I18n.t('journey_activities.modified_trigger_journey_begins', phase_name: phase_name)]
      end

      def add_modified_trigger_phase_completed(humanized_changes, old_trigger, new_trigger)
        old_phase_name = get_phase_name_from_trigger(old_trigger)
        new_phase_name = get_phase_name_from_trigger(new_trigger)
        humanized_changes << [I18n.t('journey_activities.modified_trigger_phase_completed', old_phase_name: old_phase_name, new_phase_name: new_phase_name)]
      end

      def add_modified_trigger_from_time_to_phase(humanized_changes, old_trigger, new_trigger)
        old_description = format_trigger_description(old_trigger)
        new_phase_name = get_phase_name_from_trigger(new_trigger)
        new_description = I18n.t('journey_activities.set_trigger_phase_completed', phase_name: new_phase_name)
        humanized_changes << [I18n.t('journey_activities.modified_trigger', old_trigger: old_description, new_trigger: new_description)]
      end

      def add_modified_trigger_from_phase_to_time(humanized_changes, old_trigger, new_trigger)
        old_phase_name = get_phase_name_from_trigger(old_trigger)
        old_description = I18n.t('journey_activities.set_trigger_phase_completed', phase_name: old_phase_name)
        new_description = format_trigger_description(new_trigger)
        humanized_changes << [I18n.t('journey_activities.modified_trigger', old_trigger: old_description, new_trigger: new_description)]
      end

      def add_generic_trigger_change(humanized_changes, old_trigger, new_trigger)
        old_description = format_trigger_description(old_trigger)
        new_description = format_trigger_description(new_trigger)
        humanized_changes << [I18n.t('journey_activities.modified_trigger', old_trigger: old_description, new_trigger: new_description)]
      end

      def process_time_based_trigger_change(humanized_changes, old_trigger, new_trigger)
        old_time_data = old_trigger[:time_value] || {}
        new_time_data = new_trigger[:time_value] || {}

        # If old_trigger is nil or empty, treat as new trigger
        if old_trigger.blank? || old_time_data.empty?
          new_description = format_trigger_description(new_trigger)
          humanized_changes << [new_description] if new_description
          return
        end

        # Check if any time-based trigger properties changed
        if old_time_data[:days] != new_time_data[:days] ||
           old_time_data[:operator] != new_time_data[:operator] ||
           old_time_data[:condition] != new_time_data[:condition] ||
           old_time_data[:time] != new_time_data[:time]
          old_trigger_text = format_trigger_text_for_comparison(old_trigger)
          new_trigger_text = format_trigger_text_for_comparison(new_trigger)
          humanized_changes << [I18n.t('journey_activities.modified_trigger', old_trigger: old_trigger_text, new_trigger: new_trigger_text)]
        end
      end

      def process_conditions_change(humanized_changes, previous_val, new_val)

        # Handle complex condition changes structure
        if new_val.is_a?(Hash) && (new_val.key?(TransformerConstants::CHANGE_KEYS_ADDED) || new_val.key?(TransformerConstants::CHANGE_KEYS_REMOVED) || new_val.key?(TransformerConstants::CHANGE_KEYS_MODIFIED))
          process_complex_condition_changes(humanized_changes, new_val)
        else
          # Handle simple condition changes
          old_condition = format_conditions_description(previous_val)
          new_condition = format_conditions_description(new_val)

          humanized_changes << [I18n.t('journey_activities.modified_condition', old_condition: old_condition, new_condition: new_condition)]
        end
      end

      def process_complex_condition_changes(humanized_changes, changes)

        # Process added conditions - check both string and symbol keys
        added_conditions = changes[TransformerConstants::CHANGE_KEYS_ADDED] || changes[:added]
        process_added_conditions(humanized_changes, added_conditions) if added_conditions.present?

        # Process removed conditions - check both string and symbol keys
        removed_conditions = changes[TransformerConstants::CHANGE_KEYS_REMOVED] || changes[:removed]
        process_removed_conditions(humanized_changes, removed_conditions) if removed_conditions.present?

        # Process modified conditions - check both string and symbol keys
        modified_conditions = changes[TransformerConstants::CHANGE_KEYS_MODIFIED] || changes[:modified]
        return if modified_conditions.blank?

        process_modified_conditions(humanized_changes, modified_conditions)
      end

      def process_added_conditions(humanized_changes, added_conditions)
        added_conditions.each do |_form_type, fields|
          fields.each do |_field_name, operators|
            operators.each do |operator, conditions|
              conditions.each do |condition|
                condition_text = format_condition_text(condition, operator)
                humanized_changes << [I18n.t('journey_activities.set_condition', condition: condition_text)]
              end
            end
          end
        end
      end

      def process_removed_conditions(humanized_changes, removed_conditions)
        removed_conditions.each do |_form_type, fields|
          fields.each do |_field_name, operators|
            operators.each do |operator, conditions|
              conditions.each do |condition|
                condition_text = format_condition_text(condition, operator)
                humanized_changes << [I18n.t('journey_activities.removed_condition', condition: condition_text)]
              end
            end
          end
        end
      end

      def process_modified_conditions(humanized_changes, modified_conditions)
        modified_conditions.each do |_form_type, fields|
          fields.each do |field_name, operators|
            process_field_modified_conditions(humanized_changes, field_name, operators)
          end
        end
      end

      def process_field_modified_conditions(humanized_changes, field_name, operators)
        all_removed, all_added = collect_modified_conditions_from_field(field_name, operators)

        return process_single_direction_conditions(humanized_changes, all_removed, all_added) unless all_removed.present? && all_added.present?

        process_matched_field_conditions(humanized_changes, all_removed, all_added)
      end

      def collect_modified_conditions_from_field(field_name, operators)
        all_removed = []
        all_added = []

        if removed_added_keys?(operators)
          # Format 2: { "removed": { "includes": [...] }, "added": { "includes": [...] } }
          extract_conditions_from_field_level(operators, all_removed, all_added)
        else
          # Format 1: { "includes": { "removed": [...], "added": [...] } }
          operators.each do |operator, changes|
            process_operator_changes(changes, operator, all_removed, all_added)
            collect_operator_conditions(changes, operator, all_removed, all_added)
          end
          collect_direct_added_conditions(operators, all_added)
        end

        [all_removed, all_added]
      end

      def extract_conditions_from_field_level(operators, all_removed, all_added)
        removed_data = get_removed_data(operators)
        added_data = get_added_data(operators)

        extract_conditions_from_operators_hash(removed_data, all_removed) if removed_data.present?
        extract_conditions_from_operators_hash(added_data, all_added) if added_data.present?
      end

      def extract_conditions_from_operators_hash(operator_data, result_array)
        return unless operator_data.is_a?(Hash)

        operator_data.each do |operator, conditions|
          next unless conditions.is_a?(Array)

          conditions.each { |c| c[:operator] = operator }
          result_array.concat(conditions)
        end
      end

      def process_operator_changes(changes, operator, all_removed, all_added)
        return false unless changes.is_a?(Hash)

        collect_hash_conditions(changes, operator, all_removed, all_added)
        true
      end

      def collect_hash_conditions(changes, operator, all_removed, all_added)
        removed_conditions = get_removed_data(changes)
        added_conditions = get_added_data(changes)

        assign_operator_and_concat(removed_conditions, operator, all_removed) if removed_conditions.present?
        assign_operator_and_concat(added_conditions, operator, all_added) if added_conditions.present?
      end

      def assign_operator_and_concat(conditions, operator, result_array)
        conditions.each { |c| c[:operator] = operator }
        result_array.concat(conditions)
      end

      def collect_operator_conditions(changes, operator, all_removed, all_added)
        return unless changes.is_a?(Array)

        changes.each { |c| c[:operator] = operator }
        all_added.concat(changes)
      end

      def collect_direct_added_conditions(operators, all_added)
        return unless operators.key?(TransformerConstants::CHANGE_KEYS_ADDED) || operators.key?(:added)

        added_conditions = operators[TransformerConstants::CHANGE_KEYS_ADDED] || operators[:added]
        added_conditions.each do |operator, conditions|
          conditions.each { |c| c[:operator] = operator }
          all_added.concat(conditions)
        end
      end

      def process_single_direction_conditions(humanized_changes, all_removed, all_added)
        process_removed_conditions_separately(humanized_changes, all_removed) if all_removed.present?
        process_added_conditions_separately(humanized_changes, all_added) if all_added.present?
      end

      def process_matched_field_conditions(humanized_changes, all_removed, all_added)
        removed_by_label = group_conditions_by_label(all_removed)
        added_by_label = group_conditions_by_label(all_added)
        common_labels = removed_by_label.keys & added_by_label.keys

        return process_all_separately(humanized_changes, all_removed, all_added) if common_labels.empty?

        process_common_labels(humanized_changes, common_labels, removed_by_label, added_by_label)
        process_remaining_conditions(humanized_changes, all_removed, all_added, common_labels)
      end

      def process_all_separately(humanized_changes, all_removed, all_added)
        process_removed_conditions_separately(humanized_changes, all_removed)
        process_added_conditions_separately(humanized_changes, all_added)
      end

      def process_common_labels(humanized_changes, common_labels, removed_by_label, added_by_label)
        common_labels.each do |label|
          removed_for_label = removed_by_label[label]
          added_for_label = added_by_label[label]

          min_count = [removed_for_label.length, added_for_label.length].min
          process_matching_conditions(humanized_changes, min_count, removed_for_label, added_for_label)
        end
      end

      def process_matching_conditions(humanized_changes, min_count, removed_for_label, added_for_label)
        min_count.times do |i|
          old_condition_text = format_condition_text(removed_for_label[i])
          new_condition_text = format_condition_text(added_for_label[i])
          humanized_changes << [I18n.t('journey_activities.modified_condition', old_condition: old_condition_text, new_condition: new_condition_text)]
        end
      end

      def process_remaining_conditions(humanized_changes, all_removed, all_added, common_labels)
        remaining_removed = all_removed.reject { |c| common_labels.include?(c[:label] || c[:field_label]) }
        remaining_added = all_added.reject { |c| common_labels.include?(c[:label] || c[:field_label]) }

        process_removed_conditions_separately(humanized_changes, remaining_removed) if remaining_removed.any?
        process_added_conditions_separately(humanized_changes, remaining_added) if remaining_added.any?
      end

      def process_removed_conditions_separately(humanized_changes, removed_conditions)
        removed_conditions.each do |condition|
          old_condition_text = format_condition_text(condition)
          humanized_changes << [I18n.t('journey_activities.removed_condition', condition: old_condition_text)]
        end
      end

      def process_added_conditions_separately(humanized_changes, added_conditions)
        added_conditions.each do |condition|
          new_condition_text = format_condition_text(condition)
          humanized_changes << [I18n.t('journey_activities.set_condition', condition: new_condition_text)]
        end
      end

      def format_condition_text(condition, operator_type = nil)
        field_label = condition[:label] || condition[:field_label] || 'Field'
        operator = operator_type || condition[:operator] || 'is'
        value = condition[:value]

        # Convert snake_case operators to human-readable format
        display_operator = format_operator_display(operator)

        # For is_empty and is_not_empty operators, don't include the value
        return "#{field_label} #{display_operator}" if operator == TransformerConstants::EMPTY_OPERATOR_IS_EMPTY || operator == TransformerConstants::EMPTY_OPERATOR_IS_NOT_EMPTY

        # Handle different value types for other operators
        if value.is_a?(Array)
          value_text = value.join(', ')
        elsif value.is_a?(Hash)
          value_text = value.to_s
        elsif value.is_a?(TrueClass) || value.is_a?(FalseClass)
          value_text = format_boolean_value(value)
        else
          value_text = value.to_s
        end

        "#{field_label} #{display_operator} #{value_text}"
      end

      def format_operator_display(operator)
        # Convert to string first, then get translation key or humanize
        operator_str = operator.to_s
        translation_key = TransformerConstants::OPERATOR_TRANSLATION_KEYS[operator_str]

        if translation_key
          I18n.t(translation_key, default: operator_str.humanize.downcase)
        else
          operator_str.humanize.downcase
        end
      end

      # Helper methods for better organization
      def add_trigger_description(humanized_changes)
        # For create action, try to get trigger from changes first
        changes = @entry.dig(:content, :changes)

        if changes && changes[:trigger_on].present?
          trigger_config = build_trigger_from_changes(changes[:trigger_on])
          trigger_description = format_trigger_description(trigger_config)
          humanized_changes << [trigger_description] if trigger_description
        elsif @properties[:trigger_on].present?
          trigger_description = format_trigger_description(@properties[:trigger_on])
          humanized_changes << [trigger_description] if trigger_description
        end
      end

      def build_trigger_from_changes(trigger_changes)
        return nil unless trigger_changes.is_a?(Hash)

        trigger_config = {}
        add_event_type_to_trigger(trigger_changes, trigger_config)
        add_time_value_to_trigger(trigger_changes, trigger_config)
        add_phase_info_to_trigger(trigger_changes, trigger_config)

        trigger_config
      end

      def add_event_type_to_trigger(trigger_changes, trigger_config)
        return unless trigger_changes[:event_type].is_a?(Array)

        trigger_config[:event_type] = trigger_changes[:event_type].last
      end

      def add_time_value_to_trigger(trigger_changes, trigger_config)
        return unless trigger_changes[:time_value].is_a?(Hash)

        time_value = build_time_value_hash_for_trigger(trigger_changes[:time_value])
        add_label_if_missing(time_value)
        trigger_config[:time_value] = time_value
      end

      def build_time_value_hash_for_trigger(time_value_changes)
        time_value = {}
        time_value_changes.each do |key, value|
          time_value[key] = extract_last_array_value(value)
        end
        time_value
      end

      def extract_last_array_value(value)
        value.is_a?(Array) ? value.last : value
      end

      def add_label_if_missing(time_value)
        return if !time_value[:condition] || time_value[:label]

        field_name = time_value[:condition]
        time_value[:label] = get_field_label_from_name(field_name)
      end

      def add_phase_info_to_trigger(trigger_changes, trigger_config)
        add_phase_id_to_trigger(trigger_changes, trigger_config)
        add_phase_title_to_trigger(trigger_changes, trigger_config)
      end

      def add_phase_id_to_trigger(trigger_changes, trigger_config)
        return unless trigger_changes[:phase_id].is_a?(Array)

        trigger_config[:phase_id] = trigger_changes[:phase_id].last
      end

      def add_phase_title_to_trigger(trigger_changes, trigger_config)
        return unless trigger_changes[:phase_title].is_a?(Array)

        trigger_config[:phase_title] = trigger_changes[:phase_title].last
      end

      def get_field_label_from_name(field_name)
        # Try to get label from additional_properties first
        if @additional_properties && @additional_properties[:fields]
          field_data = @additional_properties[:fields][field_name]
          return field_data[:label] if field_data && field_data[:label]
        end

        # Fallback: convert field name to human-readable format
        # Remove cf_ prefix and convert underscores to spaces, then titleize
        if field_name.start_with?('cf_')
          field_name.gsub(/^cf_/, '').tr('_', ' ').titleize
        else
          field_name.tr('_', ' ').titleize
        end
      end

      def add_conditions_description(humanized_changes)
        changes = @entry.dig(:content, :changes)

        # Try to process from changes first
        processed_from_changes = process_conditions_from_changes(humanized_changes, changes)

        # Only fall back to properties if changes didn't have conditions
        return if processed_from_changes

        process_conditions_from_properties(humanized_changes)
      end

      def process_conditions_from_changes(humanized_changes, changes)
        return false if changes.blank?
        return false if changes[:conditions_on].blank?

        added_conditions = changes[:conditions_on][TransformerConstants::CHANGE_KEYS_ADDED] || changes[:conditions_on][:added]
        return false if added_conditions.blank?

        process_complex_condition_changes(humanized_changes, changes[:conditions_on])
        true
      end

      def add_condition_message(humanized_changes, conditions_description)
        humanized_changes << [I18n.t('journey_activities.set_phase_condition', condition: conditions_description)]
      end

      def process_conditions_from_properties(humanized_changes)
        return if @properties[:conditions_on].blank?

        conditions_description = format_conditions_description(@properties[:conditions_on])
        add_condition_message(humanized_changes, conditions_description)
      end

      def process_changes(humanized_changes, changes)
        return if changes.blank?

        if array_format_changes?(changes)
          process_array_format_changes(humanized_changes, changes)
        else
          process_direct_format_changes(humanized_changes, changes)
        end
      end

      def process_array_format_changes(humanized_changes, changes)
        changes.each do |attribute, state_change|
          next unless should_process?(attribute, state_change)

          next if process_complex_conditions_in_array(humanized_changes, attribute, state_change)

          previous_val, new_val = extract_previous_and_new_values(attribute, state_change)
          process_attribute_change(humanized_changes, attribute, previous_val, new_val)
        end
      end

      def process_complex_conditions_in_array(humanized_changes, attribute, state_change)
        return true if process_trigger_on_array(humanized_changes, attribute, state_change)
        return true if process_conditions_on_array(humanized_changes, attribute, state_change)

        false
      end

      def process_trigger_on_array(_humanized_changes, attribute, state_change)
        return false unless attribute == 'trigger_on'
        return false unless state_change.is_a?(Hash) && state_change.key?('trigger_on')

        # This is not processed here, values are extracted in extract_previous_and_new_values
        false
      end

      def process_conditions_on_array(humanized_changes, attribute, state_change)
        return false unless attribute == 'conditions_on'
        return false unless state_change.is_a?(Hash) && complex_condition_keys?(state_change)

        process_complex_condition_changes(humanized_changes, state_change)
        true
      end

      def complex_condition_keys?(state_change)
        state_change.key?(TransformerConstants::CHANGE_KEYS_ADDED) || state_change.key?(TransformerConstants::CHANGE_KEYS_REMOVED) || state_change.key?(TransformerConstants::CHANGE_KEYS_MODIFIED)
      end

      def extract_previous_and_new_values(attribute, state_change)
        if attribute == 'trigger_on' && state_change.is_a?(Hash) && state_change.key?('trigger_on')
          [state_change['trigger_on'][0], state_change['trigger_on'][1]]
        else
          [get_value_or_default(state_change[0]), get_value_or_default(state_change[1])]
        end
      end

      def process_direct_format_changes(humanized_changes, changes)
        if changes.key?('model_changes')
          process_model_changes(humanized_changes, changes['model_changes'])
        else
          process_direct_changes(humanized_changes, changes)
        end
      end

      def process_model_changes(humanized_changes, model_changes)
        model_changes.each do |attribute, new_val|
          next unless should_process_direct_change?(attribute)

          process_direct_attribute_change(humanized_changes, attribute, new_val)
        end
      end

      def process_direct_changes(humanized_changes, changes)
        changes.each do |attribute, new_val|
          next unless should_process_direct_change?(attribute)

          process_direct_attribute_change(humanized_changes, attribute, new_val)
        end
      end

      def process_direct_attribute_change(humanized_changes, attribute, new_val)
        return if process_complex_conditions_direct(humanized_changes, attribute, new_val)

        process_standard_attribute_change(humanized_changes, attribute, new_val)
      end

      def process_complex_conditions_direct(humanized_changes, attribute, new_val)
        return true if process_trigger_on_direct(humanized_changes, attribute, new_val)
        return true if process_conditions_on_direct(humanized_changes, attribute, new_val)

        false
      end

      def process_trigger_on_direct(humanized_changes, attribute, new_val)
        return false unless trigger_on_attribute?(attribute) && new_val.is_a?(Hash)

        previous_val = @properties[:trigger_on]
        process_trigger_change(humanized_changes, previous_val, new_val)
        true
      end

      def trigger_on_attribute?(attribute)
        attribute == 'trigger_on' || attribute.to_s == 'trigger_on'
      end

      def process_conditions_on_direct(humanized_changes, attribute, new_val)
        return false unless conditions_on_attribute?(attribute)
        return false unless complex_condition_structure?(new_val)

        process_complex_condition_changes(humanized_changes, new_val)
        true
      end

      def conditions_on_attribute?(attribute)
        attribute.to_s.casecmp('conditions_on').zero?
      end

      def complex_condition_structure?(new_val)
        return false unless new_val.is_a?(Hash)

        new_val.key?(TransformerConstants::CHANGE_KEYS_ADDED) || new_val.key?(:added) ||
          new_val.key?(TransformerConstants::CHANGE_KEYS_REMOVED) || new_val.key?(:removed) ||
          new_val.key?(TransformerConstants::CHANGE_KEYS_MODIFIED) || new_val.key?(:modified)
      end

      def process_standard_attribute_change(humanized_changes, attribute, new_val)
        previous_val = @properties[attribute.to_sym]
        process_attribute_change(humanized_changes, attribute, previous_val, new_val)
      end

      def format_time_based_trigger(trigger_config)
        time_data = trigger_config[:time_value]
        return nil unless time_data

        return format_days_only_trigger(time_data[:days]) if days_only_trigger?(time_data)

        format_operator_based_trigger(time_data)
      end

      def days_only_trigger?(time_data)
        days = time_data[:days]
        field_name = time_data[:field_label] || time_data[:condition]
        time = time_data[:time]
        days.present? && field_name.blank? && time.blank?
      end

      def format_days_only_trigger(days)
        days_text = days.is_a?(Array) ? days.join(', ') : days
        I18n.t('journey_activities.set_trigger_days', days: days_text)
      end

      def format_operator_based_trigger(time_data)
        operator = time_data[:operator]&.downcase
        field_name = time_data[:field_label] || time_data[:condition]
        time = time_data[:time]
        days = time_data[:days]

        case operator
        when TransformerConstants::OPERATOR_BEFORE
          I18n.t('journey_activities.set_trigger_specific_time_before', days: days, field_name: field_name, time: time)
        when TransformerConstants::OPERATOR_AFTER
          I18n.t('journey_activities.set_trigger_specific_time_after', field_name: field_name, time: time)
        else
          I18n.t('journey_activities.set_trigger_specific_time_on', field_name: field_name, time: time) if field_name && time
        end
      end

      def format_trigger_text_for_comparison(trigger_config)
        time_data = trigger_config[:time_value]
        return nil unless time_data

        return format_days_only_trigger_text(time_data[:days]) if days_only_trigger?(time_data)

        format_operator_based_trigger_text(time_data)
      end

      def format_days_only_trigger_text(days)
        days_text = extract_days_text(days)
        day_label = get_day_label(days_text)
        "#{I18n.t('admin.automation_summary.after')} #{days_text} #{day_label}"
      end

      def extract_days_text(days)
        return days[1] if days.is_a?(Array) && days.length == 2
        return days.join(', ') if days.is_a?(Array)

        days
      end

      def format_operator_based_trigger_text(time_data)
        operator = time_data[:operator]&.downcase
        field_name = time_data[:field_label] || time_data[:condition]
        time = time_data[:time]
        days = time_data[:days]

        case operator
        when TransformerConstants::OPERATOR_BEFORE
          format_before_trigger(days, field_name, time)
        when TransformerConstants::OPERATOR_AFTER
          format_after_trigger(days, field_name, time)
        when TransformerConstants::OPERATOR_ON
          format_on_trigger(days, field_name, time)
        else
          "#{I18n.t('fs_On')} #{field_name} #{I18n.t('at')} #{time}" if field_name && time
        end
      end

      def format_before_trigger(days, field_name, time)
        days_text = extract_days_text(days)
        day_label = get_day_label(days_text)
        "#{days_text} #{day_label} #{I18n.t('cmdb.contract.before')} #{field_name} #{I18n.t('at')} #{time}"
      end

      def format_after_trigger(days, field_name, time)
        days_text = extract_days_text(days)
        day_label = get_day_label(days_text)
        "#{days_text} #{day_label} #{I18n.t('admin.automation_summary.after')} #{field_name} #{I18n.t('at')} #{time}"
      end

      def get_day_label(days_text)
        # For non-numeric strings, use singular form
        return I18n.t('date.day') unless days_text.to_s.match?(/^\d+$/)

        days_count = days_text.to_s.to_i
        if days_count == 1
          I18n.t('date.day')
        else
          I18n.t('cmdb.contract.before_day')
        end
      end

      def format_on_trigger(_days, field_name, time)
        "#{I18n.t('fs_On')} #{field_name} #{I18n.t('at')} #{time}"
      end

      def format_boolean_value(value)
        case value
        when true
          I18n.t('journey_activities.selected')
        when false
          I18n.t('journey_activities.not_selected')
        else
          value
        end
      end

      def format_single_condition(condition)
        return 'No condition' if condition.blank?

        field = condition[:label] || condition[:field_label] || condition[:field_name]
        operator = condition[:operator] || 'is'
        operator_text = format_operator_display(operator)
        value = condition[:value]

        # Handle different value types
        if value.is_a?(Array)
          value_text = value.join(', ')
        elsif value.is_a?(Hash)
          value_text = value.to_s
        elsif value.is_a?(TrueClass) || value.is_a?(FalseClass)
          value_text = format_boolean_value(value)
        else
          value_text = value.to_s
        end

        "#{field} #{operator_text} #{value_text}"
      end
    end
  end
end
