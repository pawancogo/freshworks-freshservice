# frozen_string_literal: true
require_relative 'audit_log_helpers'
require_relative 'field_options_helpers'
require_relative 'form_field_helpers'

module AuditLog
  module Transformers
    class Activity < AuditLog::Transformers::ModuleTransformer
      include AuditLogHelpers
      include FieldOptionsHelpers
      include FormFieldHelpers

      IGNORE_KEYS = Set.new(COMMON_IGNORE_KEYS + [TransformerConstants::FIELD_ACTIVITY_ID, TransformerConstants::FIELD_PARENT_ACTIVITY_REF_ID, TransformerConstants::FIELD_IS_CHILD_ACTIVITY]).freeze

      def process_transformer_specific_create(humanized_changes)
        # Activity type
        process_activity_type(humanized_changes)

        # Mandatory field
        process_mandatory_field(humanized_changes)

        # Trigger
        process_trigger(humanized_changes)

        # Condition
        process_condition(humanized_changes)

        # Configuration based on activity type
        process_activity_configuration(humanized_changes)
      end

      def process_transformer_specific_update(humanized_changes, changes)
        # Skip processing if only system attributes changed
        return [] if should_skip_system_only_changes?(changes)

        # Process changes if available
        if changes.present?
          process_changes(humanized_changes, changes)
        else
          process_activity_configuration(humanized_changes)
        end
      end

      def object_name(properties)
        properties[:name]
      end

      def object_linkable?
        true # Activities can be linked
      end

      def transform
        transformed_data = super
        return if transformed_data.blank?
        # Get journey id and phase id from associations for frontend URL generation
        transformed_data[:journey_id] = get_journey_id_from_associations if get_journey_id_from_associations
        transformed_data[:phase_id] = get_phase_id_from_associations if get_phase_id_from_associations
        transformed_data
      end

      private

      def ignore_keys
        IGNORE_KEYS
      end

      def should_process?(attribute, state_change)
        # Convert attribute to string before calling super to avoid Symbol#include? error
        attribute = attribute.to_s.downcase
        return false if ignore_keys.include?(attribute)

        # Handle hash format state changes (like configuration, trigger_on, conditions_on)
        return true if state_change.is_a?(Hash) # Always process hash format changes

        # For array format, use the base class logic
        super(attribute, state_change)
      end

      def process_changes(humanized_changes, changes)
        return if changes.blank?

        log_processing_start("activity changes", "Processing #{changes.length} changes")

        changes.each do |attribute, state_change|
          next unless should_process?(attribute, state_change)

          if state_change.is_a?(Hash)
            process_attribute_change(humanized_changes, attribute, nil, state_change)
          else
            previous_val = get_value_or_default(state_change[0])
            new_val = get_value_or_default(state_change[1])
            process_attribute_change(humanized_changes, attribute, previous_val, new_val)
          end
        end

        log_processing_end("activity changes", "Processed #{humanized_changes.length} total changes")
      end

      def process_attribute_change(humanized_changes, attribute, previous_val, new_val)
        log_debug("Processing attribute change: #{attribute}")

        attribute_key = attribute.to_s
        handler = find_attribute_handler(attribute_key)
        if handler
          send(handler, humanized_changes, previous_val, new_val)
        else
          process_generic_attribute_change(humanized_changes, attribute, previous_val, new_val)
        end
      end

      def find_attribute_handler(attribute_key)
        attribute_handlers = {
          TransformerConstants::FIELD_NAME => :handle_name_change,
          TransformerConstants::FIELD_TYPE => :handle_type_change,
          TransformerConstants::FIELD_IS_MANDATORY => :handle_mandatory_change,
          TransformerConstants::FIELD_TRIGGER_ON => :handle_trigger_change,
          TransformerConstants::FIELD_CONDITIONS_ON => :handle_conditions_change,
          TransformerConstants::FIELD_CONFIGURATION => :handle_configuration_change,
          TransformerConstants::FIELD_SERVICE_REQUEST_CONFIG => :handle_service_request_config_change,
          TransformerConstants::FIELD_EMAIL_CONFIG => :handle_email_config_change,
          TransformerConstants::FIELD_TASK_CONFIG => :handle_task_config_change,
          TransformerConstants::FIELD_APPROVAL_CONFIG => :handle_approval_config_change,
          TransformerConstants::CHILD_ACTIVITIES => :handle_child_activities_change
        }
        attribute_handlers[attribute_key]
      end

      def handle_name_change(humanized_changes, previous_val, new_val)
        process_array_change(humanized_changes, :name, previous_val, new_val, 'journey_activities.modified_activity_name',
          old_name: "<b>#{previous_val}</b>", new_name: "<b>#{new_val}</b>")
      end

      def handle_type_change(humanized_changes, previous_val, new_val)
        process_activity_type_change(humanized_changes, previous_val, new_val)
      end

      def handle_mandatory_change(humanized_changes, previous_val, new_val)
        process_array_change(humanized_changes, :is_mandatory, previous_val, new_val, 'journey_activities.modified_activity_mandatory',
          old_value: "<b>#{previous_val}</b>", new_value: "<b>#{new_val}</b>")
      end

      def handle_trigger_change(humanized_changes, previous_val, new_val)
        process_trigger_change(humanized_changes, previous_val, new_val)
      end

      def handle_conditions_change(humanized_changes, previous_val, new_val)
        process_conditions_change(humanized_changes, previous_val, new_val)
      end

      def handle_configuration_change(humanized_changes, previous_val, new_val)
        process_configuration_change(humanized_changes, previous_val, new_val)
      end

      def handle_service_request_config_change(humanized_changes, previous_val, new_val)
        process_service_request_config_change(humanized_changes, previous_val, new_val)
      end

      def handle_email_config_change(humanized_changes, previous_val, new_val)
        process_email_config_change(humanized_changes, previous_val, new_val)
      end

      def handle_approval_config_change(humanized_changes, previous_val, new_val)
        process_approval_config_change(humanized_changes, previous_val, new_val)
      end

      def handle_task_config_change(humanized_changes, previous_val, new_val)
        process_task_config_change(humanized_changes, previous_val, new_val)
      end

      def handle_child_activities_change(humanized_changes, previous_val, new_val)
        process_child_activities_change(humanized_changes, previous_val, new_val)
      end

      def process_generic_attribute_change(humanized_changes, attribute, previous_val, new_val)
        attribute_name = attribute_translation(attribute)
        humanized_changes << [I18n.t('journey_activities.modified_property_value',
          property_name: attribute_name,
          old_value: previous_val,
          new_value: new_val)]
      end

      def process_activity_type(humanized_changes)
        activity_type = @properties[:type]
        log_debug("Processing activity type: #{activity_type}")

        # If activity type is not in properties, check configuration
        activity_type = @properties.dig(:configuration, :type) if activity_type.blank?

        return if activity_type.blank?

        case activity_type.upcase
        when TransformerConstants::ACTIVITY_TYPE_TASK
          humanized_changes << [I18n.t('journey_activities.set_activity_type_create_task')]
        when TransformerConstants::ACTIVITY_TYPE_TICKET
          humanized_changes << [I18n.t('journey_activities.set_activity_type_create_ticket')]
        when TransformerConstants::ACTIVITY_TYPE_SERVICE_REQUEST
          humanized_changes << [I18n.t('journey_activities.set_activity_type_create_service_request')]
        when TransformerConstants::ACTIVITY_TYPE_EMAIL
          humanized_changes << [I18n.t('journey_activities.set_activity_type_schedule_email')]
        when TransformerConstants::ACTIVITY_TYPE_APPROVAL
          humanized_changes << [I18n.t('journey_activities.set_activity_type_create_approval')]
        else
          log_debug("Unknown activity type: #{activity_type}")
          # Add a generic activity type message for unknown types
          humanized_changes << [I18n.t('journey_activities.set_activity_type_generic', activity_type: activity_type)]
        end
      end

      # Resolves activity type from properties or configuration; infers APPROVAL when
      # type is missing but approval config (approval_config or approval keys in configuration) is present.
      def resolved_activity_type
        type = @properties[:type].to_s.upcase.presence || @properties.dig(:configuration, :type).to_s.upcase.presence
        type = TransformerConstants::ACTIVITY_TYPE_APPROVAL if type.blank? && approval_activity?
        type.presence || ''
      end

      def approval_activity?
        @properties[:approval_config].present? ||
          @properties.dig(:configuration, :approval_groups).present? ||
          @properties.dig(:configuration, :approval_group_type).present?
      end

      def process_activity_type_change(humanized_changes, previous_val, new_val)
        get_activity_type_name(previous_val)
        get_activity_type_name(new_val)

        case new_val.to_s.upcase
        when TransformerConstants::ACTIVITY_TYPE_TASK
          humanized_changes << [I18n.t('journey_activities.set_activity_type_create_task')]
        when TransformerConstants::ACTIVITY_TYPE_TICKET
          humanized_changes << [I18n.t('journey_activities.set_activity_type_create_ticket')]
        # when 'SERVICE_REQUEST'
        #   humanized_changes << [I18n.t('journey_activities.set_activity_type_create_service_request')]
        when TransformerConstants::ACTIVITY_TYPE_EMAIL
          humanized_changes << [I18n.t('journey_activities.set_activity_type_schedule_email')]
        when TransformerConstants::ACTIVITY_TYPE_APPROVAL
          humanized_changes << [I18n.t('journey_activities.set_activity_type_create_approval')]
        end
      end

      def process_task_type(humanized_changes)
        task_type = @properties.dig(:configuration, :task_type) || @properties[:task_type]
        return if task_type.blank?

        translation_key = case task_type.upcase
        when TransformerConstants::TASK_TYPE_FORM then 'journey_activities.set_task_type_form'
        else 'journey_activities.set_task_type_simple'
        end # Fixed: Layout/EndAlignment

        humanized_changes << [I18n.t(translation_key)]

        # Process stakeholder
        process_stakeholder(humanized_changes)
      end

      def process_workspace(humanized_changes)
        # For ticket/service request activities, get workspace from configuration
        workspace_id = @properties.dig(:configuration, :workspace_id) || @properties.dig(:service_request_config, :workspace_id)
        return if workspace_id.blank?

        workspace_name = get_workspace_name(workspace_id)
        return if workspace_name.blank?

        humanized_changes << [I18n.t('journey_activities.set_workspace', workspace_name: workspace_name)]

      end

      def process_email_configuration(humanized_changes)
        email_config = @properties[:email_config]
        return if email_config.blank?

        log_debug("Processing email configuration")

        # Process email_from (sender)
        process_single_contact(email_config[:email_from], 'email_from', humanized_changes, 'journey_activities.set_sender')

        # Process email_to (recipients)
        process_array_contacts(email_config[:email_to], 'email_to', humanized_changes, 'journey_activities.set_recipients')

        # Process email_cc (recipients in CC)
        process_array_contacts(email_config[:email_cc], 'email_cc', humanized_changes, 'journey_activities.set_recipients_cc')

        # Process email subject
        process_configuration_field(humanized_changes, email_config, :email_subject, 'journey_activities.set_email_subject', :subject)

        # Process email body
        process_email_body(humanized_changes, email_config[:email_body])
      end

      def process_email_body(humanized_changes, email_body)
        return if email_body.blank?

        sanitized_body = sanitize_html_content(email_body)
        if sanitized_body.present?
          add_message(humanized_changes, 'journey_activities.set_email_body', { body: sanitized_body })
        else
          add_message(humanized_changes, 'journey_activities.set_email_body')
        end
      end

      def process_stakeholder(humanized_changes)
        stakeholder_id = @properties.dig(:configuration, :stakeholder_id) || @properties[:stakeholder_id]
        return if stakeholder_id.blank?

        stakeholder_name = get_stakeholder_name(stakeholder_id)
        add_conditional_message(humanized_changes, stakeholder_name.present?,
          'journey_activities.set_stakeholder', stakeholder_title: stakeholder_name)
      end

      def process_mandatory_field(humanized_changes)
        is_mandatory = @properties[:is_mandatory]
        return if is_mandatory.nil?

        translation_key = is_mandatory ? 'journey_activities.set_mandatory_field_true' : 'journey_activities.set_mandatory_field_false'
        add_message(humanized_changes, translation_key)
      end

      def process_trigger(humanized_changes)
        trigger_on = @properties[:trigger_on]
        return if trigger_on.blank?

        # Handle different trigger types
        return unless trigger_on.is_a?(Hash) && trigger_on[:activity_id].present?

        activity_name = get_activity_name_from_id(trigger_on[:activity_id])
        return if activity_name.blank?

        humanized_changes << [I18n.t('journey_activities.set_activity_trigger_completed', activity_name: activity_name)]

      end

      def process_trigger_change(humanized_changes, previous_val, new_val)
        # Handle hash format for trigger_on changes
        if new_val.is_a?(Hash)
          process_trigger_hash_change(humanized_changes, new_val)
          return
        end

        # Handle simple format
        if previous_val.present? && new_val.blank?
          humanized_changes << [I18n.t('journey_activities.modified_activity_trigger_none', activity_name: "<b>#{get_activity_name_from_trigger(previous_val)}</b>")]
        elsif previous_val.present? && new_val.present?
          old_activity_name = get_activity_name_from_trigger(previous_val)
          new_activity_name = get_activity_name_from_trigger(new_val)
          humanized_changes << [I18n.t('journey_activities.modified_activity_trigger_completed',
            old_activity_name: "<b>#{old_activity_name}</b>",
            new_activity_name: "<b>#{new_activity_name}</b>")]
        else
          # New trigger being set
          activity_name = get_activity_name_from_trigger(new_val)
          humanized_changes << [I18n.t('journey_activities.set_activity_trigger_completed', activity_name: activity_name)]
        end
      end

      def process_trigger_hash_change(humanized_changes, trigger_data)

        # Extract activity name and ID from the hash
        activity_name = trigger_data[:activity_name]

        # Check if this is a new trigger being set (activity_name goes from nil to a value)
        return unless activity_name.is_a?(Array) && activity_name.length == 2

        old_name = activity_name[0]
        new_name = activity_name[1]

        if old_name.nil? && new_name.present?
          # New trigger being set
          humanized_changes << [I18n.t('journey_activities.set_activity_trigger_completed', activity_name: new_name)]
        elsif old_name.present? && new_name.present?
          # Trigger activity changed
          humanized_changes << [I18n.t('journey_activities.modified_activity_trigger_completed',
                                       old_activity_name: old_name,
                                       new_activity_name: new_name)]
        end

      end

      def process_conditions_change(humanized_changes, previous_val, new_val)
        # Handle hash format for conditions_on changes
        if new_val.is_a?(Hash)
          process_complex_conditions_change(humanized_changes, previous_val || {}, new_val)
          return
        end

        # Handle complex conditions_on changes
        if previous_val.is_a?(Hash)
          process_complex_conditions_change(humanized_changes, previous_val, new_val)
        else
          # Simple condition change
          humanized_changes << [I18n.t('journey_activities.modified_condition',
            old_condition: format_condition_text(previous_val),
            new_condition: format_condition_text(new_val))]
        end
      end

      def process_complex_conditions_change(humanized_changes, old_conditions, new_conditions)
        return if new_conditions.nil?
        log_processing_start("complex conditions change")

        # Use with_indifferent_access to handle both symbol and string keys
        hashed_new_conditions = new_conditions.with_indifferent_access
        hashed_old_conditions = (old_conditions || {}).with_indifferent_access

        # Process added conditions from new_conditions
        added = hashed_new_conditions[:added]
        process_conditions_by_type(humanized_changes, added, 'added', 'journey_activities.set_activity_condition')

        # Process removed conditions - check both new_conditions (for hash format) and old_conditions (for array format)
        removed = hashed_new_conditions[:removed] || hashed_old_conditions[:removed]
        process_conditions_by_type(humanized_changes, removed, 'removed', 'journey_activities.removed_condition')

        # Process modified conditions from new_conditions
        modified = hashed_new_conditions[:modified] || hashed_new_conditions['modified']
        process_conditions_by_type(humanized_changes, modified, 'modified', 'journey_activities.modified_condition')

        log_processing_end("complex conditions change")
      end

      def process_conditions_by_type(humanized_changes, conditions_data, type, translation_key)
        return if conditions_data.blank?

        log_debug("Processing #{type} conditions")

        conditions_data.each do |_form_type, fields|
          fields.each do |_field_name, field_conditions|
            if removed_added_keys?(field_conditions)
              process_field_level_conditions(humanized_changes, field_conditions, type, translation_key)
            else
              process_format1_conditions(humanized_changes, field_conditions, type, translation_key)
            end
          end
        end
      end

      def process_format1_conditions(humanized_changes, field_conditions, type, translation_key)
        return process_modified_conditions_for_activity(humanized_changes, *collect_modified_conditions_from_field(field_conditions), translation_key) if type == 'modified'

        # Single-direction conditions (added/removed)
        conditions = collect_conditions_from_field_for_type(field_conditions, type)
        conditions.each do |condition|
          add_message(humanized_changes, translation_key, { condition: format_condition_text(condition) })
        end
      end

      def collect_conditions_from_field_for_type(field_conditions, type)
        get_data_method = (type == 'removed') ? method(:get_removed_data) : method(:get_added_data)

        field_conditions.each_with_object([]) do |(operator, changes), conditions|
          next unless changes.is_a?(Array) || changes.is_a?(Hash)

          if changes.is_a?(Array)
            collect_array_conditions(changes, operator, conditions)
          else
            collect_hash_conditions_for_type(changes, operator, get_data_method, conditions)
          end
        end
      end

      def collect_array_conditions(changes, operator, conditions)
        changes.each { |c| c[:operator] ||= operator }
        conditions.concat(changes)
      end

      def collect_hash_conditions_for_type(changes, operator, get_data_method, conditions)
        data = get_data_method.call(changes)
        return if data.blank?

        if removed_added_keys?(changes)
          conditions.concat(extract_conditions_from_operators(data))
        else
          data.each { |c| c[:operator] ||= operator }
          conditions.concat(data)
        end
      end

      def process_modified_conditions_for_activity(humanized_changes, all_removed, all_added, translation_key)
        return process_single_direction_conditions_for_activity(humanized_changes, all_removed, all_added, 'modified', translation_key) unless all_removed.present? && all_added.present?

        # Use shared helper to match conditions by label
        result = process_matched_conditions_by_label(all_removed, all_added)

        # Process matched conditions
        result[:matched].each do |pair|
          old_text = format_condition_text(pair[:removed])
          new_text = format_condition_text(pair[:added])
          # Use add_message instead of add_bold_message since the translation already has <b> tags
          add_message(humanized_changes, translation_key, old_condition: old_text, new_condition: new_text)
        end

        # Process remaining unmatched
        process_single_direction_conditions_for_activity(humanized_changes, result[:remaining_removed], result[:remaining_added], 'modified', translation_key)
      end

      def process_single_direction_conditions_for_activity(humanized_changes, all_removed, all_added, type, translation_key)
        all_removed.each do |condition|
          condition_text = format_condition_text(condition)
          add_message(humanized_changes, 'journey_activities.removed_condition', condition: condition_text)
        end

        added_translation = (type == 'added') ? translation_key : 'journey_activities.set_activity_condition'
        all_added.each do |condition|
          condition_text = format_condition_text(condition)
          add_message(humanized_changes, added_translation, condition: condition_text)
        end
      end

      def process_field_level_conditions(humanized_changes, field_conditions, type, translation_key)
        all_removed, all_added = collect_modified_conditions_from_field(field_conditions)

        return process_single_direction_conditions_for_activity(humanized_changes, all_removed, all_added, type, translation_key) unless type == 'modified' && all_removed.present? && all_added.present?

        # Use shared helper to match conditions by label
        result = process_matched_conditions_by_label(all_removed, all_added)
        # Process matched conditions
        result[:matched].each do |pair|
          old_text = format_condition_text(pair[:removed])
          new_text = format_condition_text(pair[:added])
          # Use add_message instead of add_bold_message since the translation already has <b> tags
          add_message(humanized_changes, translation_key, old_condition: old_text, new_condition: new_text)
        end

        # Process remaining unmatched
        process_single_direction_conditions_for_activity(humanized_changes, result[:remaining_removed], result[:remaining_added], type, translation_key)
      end

      # Refactored: Extracted complex logic into format_complex_condition_text
      def format_condition_text(condition)
        return get_none_value if condition.blank?

        if condition.is_a?(Hash) && condition[:conditions]&.is_a?(Array)
          format_complex_condition_text(condition)
        elsif condition.is_a?(Hash)
          format_single_condition(condition)
        else
          condition.to_s
        end
      end

      # New helper: Extracted from format_condition_text
      def format_complex_condition_text(condition)
        conditions_text = condition[:conditions].filter_map { |cond| format_single_condition(cond) }
        operator = condition[:operator] || condition['operator']

        return get_none_value unless conditions_text.any?

        # Use AND as default operator unless another operator is present and not 'and' (case-insensitive)
        if operator.present? && !operator.casecmp('and').zero?
          conditions_text.join(" #{operator.upcase} ")
        else
          and_translation = I18n.t(TransformerConstants::LOGICAL_OPERATOR_AND_TRANSLATION_KEY, default: 'AND')
          conditions_text.join(" #{and_translation} ")
        end
      end

      # Refactored: Simplified to reduce complexity
      def format_single_condition(condition)
        return get_none_value unless condition.is_a?(Hash)

        field_label = extract_field_label_from_condition_hash(condition)
        operator = condition[:operator] || condition['operator']
        value = condition[:value] || condition['value']

        field_label = format_field_name(field_label) if field_label.present?
        return field_label if operator.blank?

        format_condition_with_operator(field_label, operator, value)
      end

      def extract_field_label_from_condition_hash(condition)
        condition[:field_label] || condition['field_label'] || condition[:field_name] || condition['field_name'] || condition[:label] || condition['label']
      end

      def format_condition_with_operator(field_label, operator, value)
        humanized_operator = operator.humanize.downcase
        if value.is_a?(TrueClass) || value.is_a?(FalseClass)
          formatted_value = format_boolean_value(value)
        else
          formatted_value = format_condition_value(value)
        end

        case humanized_operator
        when 'is empty', 'is not empty'
          "#{field_label} #{humanized_operator}"
        else
          "#{field_label} #{humanized_operator} #{formatted_value}"
        end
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

      def format_due_date_field_name(due_date)
        return get_none_value unless due_date.is_a?(Hash)
        placeholder_name = due_date[:field_name]&.match(/\{\{(.+?)\}\}/)

        return get_none_value if placeholder_name.nil?

        placeholder_name = placeholder_name[1]

        additional_properties = @entry.dig(:content, :additional_properties)

        additional_properties = additional_properties.with_indifferent_access if additional_properties.present?
        placeholder = additional_properties&.dig(:field_names, placeholder_name)

        return placeholder_name.humanize if placeholder.nil?

        form_type, activity_id, is_activity_form = placeholder_name.split('.', 3)

        parts = [form_type.to_s.tr("_", " ")]
        parts << get_activity_name(activity_id) if is_activity_form.present?
        parts << placeholder[:name].to_s

        parts.compact.join(" > ").presence || get_none_value
      end

      def process_condition(humanized_changes)
        conditions_on = @properties[:conditions_on]
        return if conditions_on.blank?

        condition_text = format_condition_text(conditions_on)
        add_conditional_message(humanized_changes, condition_text.present? && condition_text != get_none_value,
          'journey_activities.set_condition', condition: condition_text)
      end

      def process_activity_configuration(humanized_changes)
        configuration = @properties[:configuration]
        return if configuration.blank?

        log_processing_start("activity configuration", "Type: #{@properties[:type]}")

        case @properties[:type].to_s.upcase
        when TransformerConstants::ACTIVITY_TYPE_TASK
          process_task_configuration(humanized_changes, configuration)
        when TransformerConstants::ACTIVITY_TYPE_TICKET
          process_ticket_configuration(humanized_changes, configuration)
        when TransformerConstants::ACTIVITY_TYPE_SERVICE_REQUEST
          process_service_request_configuration(humanized_changes, configuration)
        when TransformerConstants::ACTIVITY_TYPE_APPROVAL
          process_approval_configuration(humanized_changes, configuration)
        else
          # TransformerConstants::ACTIVITY_TYPE_EMAIL
          process_email_configuration(humanized_changes)
        end

        process_journey_data_field(humanized_changes, configuration)
        process_activity_form_field_changes(humanized_changes, configuration)

        log_processing_end("activity configuration")
      end

      def process_journey_data_field(humanized_changes, configuration)
        return unless configuration[:journey_data].present? && configuration[:journey_data].any?

        journey_data_array = Array(configuration[:journey_data])
        journey_data_array.each do |item|
          journey_data_text = format_single_journey_data_item(item)
          next if journey_data_text.blank?
          humanized_changes << [I18n.t('journey_activities.added_journey_data', journey_data: journey_data_text)]
        end
      end

      def process_task_configuration(humanized_changes, configuration)
        log_debug("Processing task configuration")

        process_task_type_field(humanized_changes, configuration)
        # Check for title in multiple possible keys (form_title, title)
        task_title = configuration[:form_title] || configuration[:title]
        add_message(humanized_changes, 'journey_activities.set_task_title', task_title: task_title) if task_title.present?
        process_task_description_field(humanized_changes, configuration)
        process_due_date_field(humanized_changes, configuration)
        process_stakeholder(humanized_changes)
      end

      def process_task_type_field(humanized_changes, configuration)
        translation_key = case configuration[:task_type].upcase
        when TransformerConstants::TASK_TYPE_FORM then 'journey_activities.set_task_type_form'
        else 'journey_activities.set_task_type_simple'
        end

        add_message(humanized_changes, translation_key)
      end

      def process_task_description_field(humanized_changes, configuration)
        description = configuration[:form_description] || configuration[:description] || configuration[:task_description]
        add_conditional_message(humanized_changes, description.present?,
          'journey_activities.set_task_description', task_description: description)
      end

      def process_due_date_field(humanized_changes, configuration)
        return if configuration[:due_date].blank?

        due_date_message = format_due_date(configuration[:due_date])
        humanized_changes << [due_date_message]
      end

      def process_ticket_configuration(humanized_changes, configuration)
        process_common_configuration_fields(humanized_changes, configuration)
        process_requested_for_field(humanized_changes, configuration)
      end

      def process_common_configuration_fields(humanized_changes, configuration)
        # Workspace
        process_workspace_field(humanized_changes, configuration)

        # Agent group
        process_agent_group_field(humanized_changes, configuration)

        # Subject
        process_configuration_field(humanized_changes, configuration, :subject, 'journey_activities.set_ticket_subject', :subject)
      end

      def process_workspace_field(humanized_changes, configuration)
        return if configuration[:workspace_id].blank?

        workspace_name = get_workspace_name(configuration[:workspace_id])
        add_conditional_message(humanized_changes, workspace_name.present?,
          'journey_activities.set_workspace', workspace_name: workspace_name)
      end

      def process_agent_group_field(humanized_changes, configuration)
        return if configuration[:agent_group_id].blank?

        agent_group_name = get_agent_group_name(configuration[:agent_group_id])
        add_conditional_message(humanized_changes, agent_group_name.present?,
          'journey_activities.set_agent_group', group_name: agent_group_name)
      end

      def process_requested_for_field(humanized_changes, configuration)
        if configuration[:requested_for_id].present?
          requested_for_name = get_requested_for_name(configuration[:requested_for_id])
          add_conditional_message(humanized_changes, requested_for_name.present?,
            'journey_activities.set_requested_for', { requested_for: requested_for_name })
        elsif configuration[:requested_for].present?
          add_message(humanized_changes, 'journey_activities.set_requested_for', { requested_for: configuration[:requested_for] })
        end
      end

      def process_approval_configuration(humanized_changes, configuration = nil)
        add_message(humanized_changes, 'journey_activities.set_approval_group_type', approval_group_type: get_approval_group_type(configuration[:approval_group_type], "approval_group_type"))
        add_message(humanized_changes, 'journey_activities.set_approval_action', approval_action: get_approval_action(configuration[:approval_action], "approval_action"))
        add_message(humanized_changes, 'journey_activities.set_rejection_action', rejection_action: get_approval_action(configuration[:rejection_action], "rejection_action"))
        process_approval_groups(humanized_changes, configuration)
      end

      def process_approval_groups(humanized_changes, configuration)
        groups = configuration[:approval_groups]
        groups.each do |group|
          group_changes = []
          group_changes << Array.wrap(approval_group_translation('set_approval_group_name', { group_name: group[:approval_group_name] }))

          process_group_information(group, group_changes)
          group_changes <<  Array.wrap(approval_group_translation('set_default_template')) if group[:is_default_template]
          group_changes <<  Array.wrap(approval_group_translation('set_approval_subject', {subject: group[:approval_subject]})) if group[:approval_subject]
          group_changes <<  Array.wrap(approval_group_translation('set_approval_body', {email_body: sanitize_html_content(group[:approval_body])})) if group[:approval_body]
          humanized_changes << group_changes
        end
      end

      def process_group_information(group, group_changes)
        type = get_approval_group_info(group[:approval_type], 'approval_type', group[:approval_group_name], 'approval_groups')
        group_changes << Array.wrap(approval_group_translation('set_approval_type', approval_type: type))
        if group[:approval_from].present?
          email_from = get_approval_group_info(group[:approval_from][:id], 'approval_from', group[:approval_group_name], 'approval_groups')
          group_changes << Array.wrap(approval_group_translation('set_approval_from', approval_from: email_from))
        end
        approvers = process_approvers(group[:approvers], 'approvers', group[:approval_group_name], 'approval_groups')
        group_changes << Array.wrap(approval_group_translation('set_approvers', approvers: approvers))
      end

      def process_approvers(approvers, approver_key, group_name, group_key)
        results = Array(approvers).filter_map do |approver|
          result = build_approver_name(approver, approver_key, group_name, group_key)
          result.presence
        end
        results.flatten.compact.uniq.join(', ')
      end

      def build_approver_name(approver, approver_key, group_name, group_key)
        approver = approver.with_indifferent_access if approver.respond_to?(:with_indifferent_access)
        source = approver[:source].to_s.upcase
        approvers = []
        case source
        when 'STAKEHOLDER'
          ids = approver[:source_id]
          approvers = get_approver_group_info(ids, approver_key, 'source_id', 'stakeholder', group_name, group_key)
        when 'USER'
          ids = approver[:user_id]
          approvers = get_approver_group_info(ids, approver_key, 'user_id', 'user', group_name, group_key)
        when 'AGENT_GROUP'
          ids = approver[:group_id]
          approvers = get_approver_group_info(ids, approver_key, 'group_id', 'agent_group', group_name, group_key)
        when 'REQUESTER_GROUP'
          ids = approver[:group_id]
          approvers = get_approver_group_info(ids, approver_key, 'group_id', 'requester_group', group_name, group_key)
        else
          approvers = []
        end
        approvers.uniq
      end

      def process_service_request_configuration(humanized_changes, configuration = nil)
        config = configuration || @properties[:service_request_config] || @properties[:configuration]

        process_common_configuration_fields(humanized_changes, config)
        process_requested_for_field(humanized_changes, config)
      end

      def get_activity_type_name(type)
        return get_none_value if type.blank?
        TransformerConstants::ACTIVITY_TYPE_MAP[type.to_s.upcase] || type.to_s.humanize
      end

      def get_workspace_name(workspace_id = nil)
        return get_none_value if workspace_id.blank?

        # Look up workspace name from associations
        assoc = @associations.deep_symbolize_keys
        workspace_data = assoc.dig(:workspace, workspace_id.to_s.to_sym)
        return get_none_value unless workspace_data

        workspace_data[:name] || workspace_data['name'] || get_none_value
      end

      def get_agent_group_name(agent_group_id)
        return get_none_value if agent_group_id.blank?

        # Look up agent group name from associations
        assoc = @associations.deep_symbolize_keys
        agent_group_data = assoc.dig(:agent_groups, agent_group_id.to_s.to_sym)
        return get_none_value unless agent_group_data

        agent_group_data[:name] || agent_group_data['name'] || get_none_value
      end

      def get_requested_for_name(requested_for_id)
        return get_none_value if requested_for_id.blank?

        additional_properties = @entry.dig(:content, :additional_properties)
        return get_none_value unless additional_properties

        additional_properties = additional_properties.deep_symbolize_keys
        requested_for_data = additional_properties.dig(:requested_for, requested_for_id.to_s.to_sym)
        return get_none_value unless requested_for_data

        requested_for_data[:title] || requested_for_data['title'] || get_none_value
      end

      def get_approval_action(action_id, action_name)
        return get_none_value if action_id.blank?

        additional_changes = @entry.dig(:content, :additional_changes)&.with_indifferent_access
        additional_changes&.dig(action_name.to_sym, action_id.to_s.to_sym, :value) || get_none_value
      end

      def get_approval_group_type(group_id, group_type)
        return get_none_value if group_id.blank?

        additional_changes = @entry.dig(:content, :additional_changes)&.with_indifferent_access
        additional_changes&.dig(group_type.to_sym, group_id.to_s.to_sym, :value) || get_none_value
      end

      def get_approval_group_info(key_id, key, group_name, group_key)
        return get_none_value if key_id.blank?

        additional_changes = @entry.dig(:content, :additional_changes)&.with_indifferent_access
        additional_changes&.dig(group_key.to_sym, group_name.to_sym, key.to_sym, key_id.to_s.to_sym, :value) || get_none_value
      end

      def get_approver_group_info(key_ids, key, key_source_id, key_source, group_name, group_key)
        return get_none_value if key_ids.blank?
        approvers = []
        additional_changes = @entry.dig(:content, :additional_changes)&.with_indifferent_access
        Array(key_ids).each do |key_id|
          label = additional_changes&.dig(group_key.to_sym, group_name.to_sym, key.to_sym, key_source.to_sym, key_source_id.to_sym, key_id.to_s.to_sym, :value) || get_none_value
          approvers << label
        end
        approvers
      end

      def get_email_contact_name(contact_id, contact_type)
        return get_none_value if contact_id.blank?

        additional_changes = @entry.dig(:content, :additional_changes)&.deep_symbolize_keys
        return get_none_value unless additional_changes&.key?(contact_type.to_sym)

        contact_data = additional_changes[contact_type.to_sym][contact_id.to_s.to_sym]
        return get_none_value unless contact_data&.key?(:value)

        contact_data[:value]
      end

      def get_activity_name_from_id(activity_id)
        # This would need to be implemented based on how activity names are retrieved
        # For now, return a placeholder
        "Activity #{activity_id}"
      end

      def get_activity_name(activity_id)
        return get_none_value if activity_id.blank?

        activities = @entry.dig(:content, :additional_properties, :activities)
        activity = activities[activity_id.to_s] || activities[activity_id.to_s.to_sym] if activities.present?
        activity && activity[:name] || activity_id.to_s
      end

      def get_activity_name_from_trigger(trigger_data)
        return get_none_value if trigger_data.blank?

        if trigger_data.is_a?(Hash) && trigger_data[:activity_id].present?
          get_activity_name_from_id(trigger_data[:activity_id])
        else
          get_none_value
        end
      end

      # Refactored: Extracted comparison logic into helpers
      def process_configuration_change(humanized_changes, previous_val, new_val)
        return if should_ignore_configuration_change?(new_val)

        # 1. New configuration being set (nil to hash)
        if previous_val.nil? && new_val.is_a?(Hash)
          if contains_array_format_changes?(new_val)
            process_configuration_array_changes(humanized_changes, new_val)
          else
            process_configuration_new_values(humanized_changes, new_val)
          end
          return
        end

        return unless previous_val.is_a?(Hash)

        process_workspace_id_comparison(humanized_changes, previous_val, new_val)
        process_agent_group_id_comparison(humanized_changes, previous_val, new_val)
        process_subject_comparison(humanized_changes, previous_val, new_val)
        process_requested_for_id_comparison(humanized_changes, previous_val, new_val)

        process_journey_data_changes_comparison(humanized_changes, previous_val[:journey_data], new_val[:journey_data])

        process_email_configuration_changes(humanized_changes, previous_val, new_val) if @properties[:type] == TransformerConstants::ACTIVITY_TYPE_EMAIL
        process_approval_configuration_changes(humanized_changes, previous_val, new_val) if @properties[:type] == TransformerConstants::ACTIVITY_TYPE_APPROVAL
        process_task_configuration_changes(humanized_changes, previous_val, new_val) if @properties[:type] == TransformerConstants::ACTIVITY_TYPE_TASK

        # Process form field changes for all activity types
        process_activity_form_field_changes(humanized_changes, new_val)
      end

      def process_due_date_comparison(humanized_changes, changes)
        old_due_date = create_old_due_date_object(changes)
        configuration = @properties[:configuration]
        current_due_date = configuration[:due_date]

        return unless old_due_date != current_due_date

        old_due_date = format_due_date(old_due_date)
        new_due_date = format_due_date(current_due_date)
        humanized_changes << [I18n.t('journey_activities.modified_due_date',
                                     old_due_date: "<b>#{old_due_date}</b>",
                                     new_due_date: "<b>#{new_due_date}</b>")]
      end

      def create_old_due_date_object(changes)
        configuration = @properties[:configuration]
        current_due_date = configuration[:due_date]
        due_date = changes[:due_date].with_indifferent_access

        first_values = {
          days:       due_date.dig(:days, 0),
          time:       due_date.dig(:time, 0),
          operator:   due_date.dig(:operator, 0),
          field_name: due_date.dig(:field_name, 0)
        }
        return if first_values.values.all?(&:nil?)

        {
          days:       first_values[:days] || current_due_date&.dig(:days),
          time:       first_values[:time] || current_due_date&.dig(:time),
          operator:   first_values[:operator] || current_due_date&.dig(:operator),
          field_name: first_values[:field_name] || current_due_date&.dig(:field_name)
        }.compact
      end

      # New helpers for process_configuration_change comparison
      def process_workspace_id_comparison(humanized_changes, old_config, new_config)
        return unless old_config[:workspace_id] != new_config[:workspace_id]

        old_workspace = get_workspace_name(old_config[:workspace_id])
        new_workspace = get_workspace_name(new_config[:workspace_id])
        humanized_changes << [I18n.t('journey_activities.modified_workspace', old_workspace: "<b>#{old_workspace}</b>", new_workspace: "<b>#{new_workspace}</b>")]
      end

      def process_agent_group_id_comparison(humanized_changes, old_config, new_config)
        return unless old_config[:agent_group_id] != new_config[:agent_group_id]

        old_group = get_agent_group_name(old_config[:agent_group_id])
        new_group = get_agent_group_name(new_config[:agent_group_id])
        humanized_changes << [I18n.t('journey_activities.modified_agent_group', old_agent_group: "<b>#{old_group}</b>", new_agent_group: "<b>#{new_group}</b>")]
      end

      def process_subject_comparison(humanized_changes, old_config, new_config)
        return unless old_config[:subject] != new_config[:subject]
        humanized_changes << [I18n.t('journey_activities.modified_ticket_subject', old_subject: "<b>#{old_config[:subject]}</b>", new_subject: "<b>#{new_config[:subject]}</b>")]
      end

      def process_requested_for_id_comparison(humanized_changes, old_config, new_config)
        return unless old_config[:requested_for_id] != new_config[:requested_for_id]

        old_requested_for = get_requested_for_name(old_config[:requested_for_id])
        new_requested_for = get_requested_for_name(new_config[:requested_for_id])
        humanized_changes << [I18n.t('journey_activities.modified_requested_for', old_requested_for: "<b>#{old_requested_for}</b>", new_requested_for: "<b>#{new_requested_for}</b>")]
      end
      # End new helpers for process_configuration_change comparison

      def process_configuration_new_values(humanized_changes, new_val)
        # Approval type: process approval config only
        if resolved_activity_type == TransformerConstants::ACTIVITY_TYPE_APPROVAL
          process_approval_configuration(humanized_changes, new_val)
          process_journey_data_field(humanized_changes, new_val)
          process_activity_form_field_changes(humanized_changes, new_val)
          return
        end

        # Process workspace
        if new_val[:workspace_id].present?
          workspace_name = get_workspace_name(new_val[:workspace_id])
          humanized_changes << [I18n.t('journey_activities.set_workspace', workspace_name: workspace_name)]
        end

        # Process agent group
        if new_val[:agent_group_id].present?
          group_name = get_agent_group_name(new_val[:agent_group_id])
          humanized_changes << [I18n.t('journey_activities.set_agent_group', group_name: group_name)]
        end

        # Process subject
        humanized_changes << [I18n.t('journey_activities.set_ticket_subject', subject: new_val[:subject])] if new_val[:subject].present?

        # Process requested for
        if new_val[:requested_for_id].present?
          requested_for_name = get_requested_for_name(new_val[:requested_for_id])
          humanized_changes << [I18n.t('journey_activities.set_requested_for', requested_for: requested_for_name)]
        end

        # Process journey data
        process_journey_data_changes(humanized_changes, new_val[:journey_data]) if new_val[:journey_data].present?

        # Process task form fields
        return unless new_val[:task_form] && new_val[:task_form][:fields].present?

        process_task_form_fields_from_configuration(humanized_changes, new_val[:task_form][:fields])

      end

      # Refactored: Simplified value extraction and iteration
      def process_task_form_fields_from_configuration(humanized_changes, fields)
        fields.each do |_field_id, field_data|
          field_label = extract_new_value(field_data, :label)
          next if field_label == 'ACTIVITY_FORM'
          field_required = extract_new_value(field_data, :required)

          # Add field addition message
          humanized_changes << [I18n.t('journey_activities.added_field_to_activity_form', field_name: field_label)] if field_label.present?

          # Add mandatory field message if required
          humanized_changes << [I18n.t('journey_activities.set_mandatory_field_true')] if field_required == true
        end
      end

      # New helper: Extracts the new value from a [old, new] array, or returns the value directly
      def extract_new_value(data, key)
        value = data[key]
        return value[1] if value.is_a?(Array) && value.length == 2
        value
      end

      # Refactored: Consolidated logic into a helper `extract_journey_data_item`
      def process_journey_data_changes(humanized_changes, journey_data)
        return if journey_data.blank?

        items = []

        if journey_data.is_a?(Hash)
          journey_data.each do |_field_name, field_data|
            item = extract_journey_data_item(field_data)
            items << item if item
          end
        elsif journey_data.is_a?(Array)
          journey_data.each do |data_item|
            item = extract_journey_data_item(data_item)
            items << item if item
          end
        end

        items.each do |item|
          journey_data_text = format_journey_data([item])
          humanized_changes << [I18n.t('journey_activities.added_journey_data', journey_data: journey_data_text)]
        end
      end

      # New helper: Extracts journey data item handling array change format
      def extract_journey_data_item(data_item)
        return unless data_item.is_a?(Hash)

        form_type = extract_new_value(data_item, :form_type)
        field_name = extract_new_value(data_item, :field_name)
        label = resolve_label_for_extraction(data_item, form_type, field_name)

        return { form_type: form_type, field_name: field_name, label: label } if form_type && field_name
      end

      def resolve_label_for_extraction(data_item, form_type, field_name)
        label = extract_new_value(data_item, :label)
        label = lookup_label_from_additional_properties(form_type, field_name) if label.blank? && form_type.present? && field_name.present?
        label ||= field_name.to_s.humanize if field_name.present?
        label
      end

      # Refactored: Used reusable helper `process_id_array_change` and `process_simple_array_change`
      def process_configuration_array_changes(humanized_changes, config_changes)

        # Process ID-based changes
        process_id_array_change(humanized_changes, config_changes, :workspace_id,
                                :get_workspace_name, 'journey_activities.modified_workspace')
        process_id_array_change(humanized_changes, config_changes, :agent_group_id,
                                :get_agent_group_name, 'journey_activities.modified_agent_group')
        process_id_array_change(humanized_changes, config_changes, :requested_for_id,
                                :get_requested_for_name, 'journey_activities.modified_requested_for')
        process_id_array_change(humanized_changes, config_changes, :stakeholder_id,
                                :get_stakeholder_name, 'journey_activities.modified_stakeholder')

        # Process simple string changes
        process_simple_array_change(humanized_changes, config_changes, :subject,
                                    'journey_activities.modified_ticket_subject', :old_subject, :new_subject)
        process_simple_array_change(humanized_changes, config_changes, :form_title,
                                    'journey_activities.modified_task_title', :old_title, :new_title)
        # Handle 'title' key (alternative to form_title for task configuration)
        process_simple_array_change(humanized_changes, config_changes, :title,
                                    'journey_activities.modified_task_title', :old_title, :new_title)
        # Handle task description changes
        process_simple_array_change(humanized_changes, config_changes, :description,
                                    'journey_activities.modified_task_description', :old_description, :new_description)

        # Process journey data changes
        process_journey_data_array_changes(humanized_changes, config_changes[:journey_data]) if config_changes[:journey_data].is_a?(Hash)

        process_activity_form_field_changes(humanized_changes, config_changes)
        # Process email configuration changes
        process_email_configuration_array_changes(humanized_changes, config_changes)
        # Process approval configuration changes (array format)
        process_approval_configuration_array_changes(humanized_changes, config_changes)
        process_due_date_comparison(humanized_changes, config_changes) if config_changes[:due_date].is_a?(Hash)
      end

      # New helper: Processes ID changes in array format [old_id, new_id]
      def process_id_array_change(humanized_changes, config_changes, key, name_getter, i18n_key)
        change_data = config_changes[key]
        return unless change_data.is_a?(Array) && change_data.length == 2

        old_id = change_data[0]
        new_id = change_data[1]

        return if old_id == new_id

        old_name = send(name_getter, old_id)
        new_name = send(name_getter, new_id)

        humanized_changes << [translate_dynamic_change(i18n_key, old_name, new_name)]
      end

      def translate_dynamic_change(i18n_key, old_value, new_value)
        context = i18n_key.split('.').last.sub(/^modified_/, '')
        context = 'name' if context.blank?

        # Base interpolations
        interpolations = {
          "old_#{context}": "<b>#{old_value}</b>",
          "new_#{context}": "<b>#{new_value}</b>"
        }

        # Perform translation
        I18n.t(i18n_key, **interpolations)
      end

      # New helper: Processes simple string changes in array format [old_value, new_value]
      def process_simple_array_change(humanized_changes, config_changes, key, i18n_key, old_key, new_key)
        change_data = config_changes[key]
        return unless change_data.is_a?(Array) && change_data.length == 2

        old_value = change_data[0] || get_none_value
        new_value = change_data[1] || get_none_value

        return if old_value == new_value

        humanized_changes << [I18n.t(i18n_key, old_key => "<b>#{old_value}</b>", new_key => "<b>#{new_value}</b>")]
      end

      # Refactored: Simplified logic flow to reduce complexity
      def process_journey_data_array_changes(humanized_changes, journey_data)
        journey_data.each do |field_name, field_data|
          if valid_journey_data_addition?(field_data)
            item = build_journey_data_item(field_data, field_name)
            journey_data_text = format_single_journey_data_item(item)
            next if journey_data_text.blank?
            humanized_changes << [I18n.t('journey_activities.added_journey_data', journey_data: journey_data_text)]
          elsif valid_journey_data_removal?(field_data)
            item = build_journey_data_item_from_removal(field_data, field_name)
            journey_data_text = format_single_journey_data_item(item)
            next if journey_data_text.blank?
            humanized_changes << [I18n.t('journey_activities.removed_journey_data', journey_data: journey_data_text)]
          end
        end
      end

      def valid_journey_data_addition?(field_data)
        return false unless field_data.is_a?(Hash)

        form_type_array = field_data[:form_type]
        form_type_array.is_a?(Array) && form_type_array.length == 2 &&
          form_type_array[0].nil? && form_type_array[1].present?
      end

      def valid_journey_data_removal?(field_data)
        return false unless field_data.is_a?(Hash)

        form_type_array = field_data[:form_type]
        form_type_array.is_a?(Array) && form_type_array.length == 2 &&
          form_type_array[0].present? && form_type_array[1].nil?
      end

      def build_journey_data_item(field_data, field_name)
        form_type = field_data[:form_type][1]
        field_name_val = extract_new_value(field_data, :field_name) || field_name
        label = extract_new_value(field_data, :label)

        # If label is not present, try to look it up from additional_properties.field_names
        if label.blank? && form_type.present? && field_name_val.present?
          field_lookup_key = "#{form_type}.#{field_name_val}"
          field_name_data = get_field_name_from_additional_properties(field_lookup_key)
          label = field_name_data[:name] || field_name_data['name'] if field_name_data
        end

        # Fallback to humanizing field_name if label is still blank
        label ||= field_name_val.to_s.humanize

        { form_type: form_type, field_name: field_name_val, label: label }
      end

      def build_journey_data_item_from_removal(field_data, field_name)
        # For removals, extract the old value (index 0) instead of new value (index 1)
        form_type = extract_form_type_from_removal(field_data)
        field_name_val = extract_old_value(field_data, :field_name) || field_name
        label = resolve_label_for_removal(field_data, form_type, field_name_val)

        { form_type: form_type, field_name: field_name_val, label: label }
      end

      def extract_form_type_from_removal(field_data)
        return nil unless field_data[:form_type].is_a?(Array) && field_data[:form_type].length >= 1

        field_data[:form_type][0]
      end

      def resolve_label_for_removal(field_data, form_type, field_name_val)
        label = extract_old_value(field_data, :label)
        label = lookup_label_from_additional_properties(form_type, field_name_val) if label.blank? && form_type.present? && field_name_val.present?
        label ||= field_name_val.to_s.humanize if field_name_val.present?
        label
      end

      def lookup_label_from_additional_properties(form_type, field_name_val)
        field_lookup_key = "#{form_type}.#{field_name_val}"
        field_name_data = get_field_name_from_additional_properties(field_lookup_key)
        field_name_data[:name] || field_name_data['name'] if field_name_data
      end

      # Helper: Extracts the old value from a [old, new] array, or returns the value directly
      def extract_old_value(data, key)
        value = data[key]
        return value[0] if value.is_a?(Array) && value.length >= 1
        value
      end

      def process_service_request_config_change(humanized_changes, previous_val, new_val)
        process_configuration_change(humanized_changes, previous_val, new_val)
      end

      def process_email_config_change(humanized_changes, previous_val, new_val)
        return unless previous_val.is_a?(Hash) && new_val.is_a?(Hash)

        # Compare sender changes
        if previous_val[:sender] != new_val[:sender]
          humanized_changes << [I18n.t('journey_activities.modified_property_value',
            property_name: 'Sender',
            old_value: previous_val[:sender],
            new_value: new_val[:sender])]
        end

        # Compare recipients changes
        process_recipients_changes(humanized_changes, previous_val[:recipients], new_val[:recipients])
        process_cc_recipients_changes(humanized_changes, previous_val[:cc_recipients], new_val[:cc_recipients])

        # Compare subject changes
        if previous_val[:subject] != new_val[:subject]
          humanized_changes << [I18n.t('journey_activities.modified_property_value',
            property_name: 'Email subject',
            old_value: previous_val[:subject],
            new_value: new_val[:subject])]
        end

        # Compare body changes
        return unless previous_val[:body] != new_val[:body]

        old_body = sanitize_html_content(previous_val[:body])
        new_body = sanitize_html_content(new_val[:body])
        humanized_changes << [I18n.t('journey_activities.modified_email_body_content',
          old_body: "<b>#{old_body}</b>",
          new_body: "<b>#{new_body}</b>")]

      end

      def process_approval_config_change(humanized_changes, previous_val, new_val)
        process_configuration_change(humanized_changes, previous_val, new_val)
      end

      def process_task_config_change(humanized_changes, previous_val, new_val)
        return unless previous_val.is_a?(Hash) && new_val.is_a?(Hash)

        # Compare task title changes
        humanized_changes << [I18n.t('journey_activities.modified_task_title', old_title: "<b>#{previous_val[:form_title]}</b>", new_title: "<b>#{new_val[:form_title]}</b>")] if previous_val[:form_title] != new_val[:form_title]

        # Compare task description changes
        humanized_changes << [I18n.t('journey_activities.modified_task_description', old_description: "<b>#{previous_val[:form_description]}</b>", new_description: "<b>#{new_val[:form_description]}</b>")] if previous_val[:form_description] != new_val[:form_description]

        # Compare due date changes
        if previous_val[:due_date] != new_val[:due_date]
          humanized_changes << [I18n.t('journey_activities.modified_property_value',
            property_name: 'Due date',
            old_value: previous_val[:due_date],
            new_value: new_val[:due_date])]
        end

        # Compare stakeholder changes
        return unless previous_val[:stakeholder_id] != new_val[:stakeholder_id]

        old_stakeholder = get_stakeholder_name(previous_val[:stakeholder_id])
        new_stakeholder = get_stakeholder_name(new_val[:stakeholder_id])
        humanized_changes << [I18n.t('journey_activities.modified_stakeholder', old_stakeholder: old_stakeholder, new_stakeholder: new_stakeholder)]

      end

      def process_journey_data_changes_comparison(humanized_changes, old_data, new_data)
        old_data = Array(old_data || [])
        new_data = Array(new_data || [])

        added_data = new_data - old_data
        removed_data = old_data - new_data

        added_data.each do |item|
          journey_data_text = format_single_journey_data_item(item)
          next if journey_data_text.blank?
          humanized_changes << [I18n.t('journey_activities.added_journey_data', journey_data: journey_data_text)]
        end

        removed_data.each do |item|
          journey_data_text = format_single_journey_data_item(item)
          next if journey_data_text.blank?
          humanized_changes << [I18n.t('journey_activities.removed_journey_data', journey_data: journey_data_text)]
        end
      end

      # Formats a single journey data item
      def format_single_journey_data_item(item)
        return get_none_value if item.blank?
        return item.to_s unless item.is_a?(Hash)

        form_type = item[:form_type] || item['form_type']
        field_name_key = item[:field_name] || item['field_name']
        label = resolve_label_for_formatting(item, form_type, field_name_key)

        format_journey_item_with_label(form_type, label, field_name_key, item)
      end

      def resolve_label_for_formatting(item, form_type, field_name_key)
        label = item[:label] || item['label']
        label = lookup_label_from_additional_properties(form_type, field_name_key) if label.blank? && form_type.present? && field_name_key.present?
        label ||= field_name_key.to_s.humanize if field_name_key.present?
        label
      end

      def format_journey_item_with_label(form_type, label, field_name_key, item)
        return "#{form_type.humanize} > #{label.to_s}" if form_type.present? && label.present?
        return label.to_s if label.present?
        return field_name_key.to_s.humanize if field_name_key.present?

        item.to_s
      end

      # Refactored: Simplified by using next unless instead of nested checks
      # Formats multiple journey data items (kept for backward compatibility)
      def format_journey_data(journey_data_array)
        return get_none_value if journey_data_array.blank?

        formatted_parts = journey_data_array.filter_map do |item|
          format_single_journey_data_item(item)
        end

        formatted_parts.join(' > ')
      end

      def get_field_name_from_additional_properties(field_lookup_key)
        additional_properties = @entry.dig(:content, :additional_properties)
        return nil unless additional_properties

        additional_properties = additional_properties.with_indifferent_access
        field_names = additional_properties[:field_names] || additional_properties['field_names']
        return nil unless field_names

        field_names[field_lookup_key] || field_names[field_lookup_key.to_sym]
      end

      def process_recipients_changes(humanized_changes, old_recipients, new_recipients)
        old_recipients = Array(old_recipients || [])
        new_recipients = Array(new_recipients || [])

        added_recipients = new_recipients - old_recipients
        removed_recipients = old_recipients - new_recipients

        added_recipients.each do |recipient|
          humanized_changes << [I18n.t('journey_activities.set_property_value',
            property_name: 'Added recipient',
            value: recipient)]
        end

        removed_recipients.each do |recipient|
          humanized_changes << [I18n.t('journey_activities.set_property_value',
            property_name: 'Removed recipient',
            value: recipient)]
        end
      end

      def process_cc_recipients_changes(humanized_changes, old_cc, new_cc)
        old_cc = Array(old_cc || [])
        new_cc = Array(new_cc || [])

        added_cc = new_cc - old_cc
        removed_cc = old_cc - new_cc

        if added_cc.any?
          recipients = added_cc.join(', ')
          humanized_changes << [I18n.t('journey_activities.set_property_value',
            property_name: 'Added CC recipients',
            value: recipients)]
        end

        return unless removed_cc.any?

        recipients = removed_cc.join(', ')
        humanized_changes << [I18n.t('journey_activities.set_property_value',
            property_name: 'Removed CC recipients',
            value: recipients)]

      end

      def contains_array_format_changes?(hash)
        return false unless hash.is_a?(Hash)

        hash.values.any? do |value|
          case value
          when Array
            value.length == 2 # [old_value, new_value] format
          when Hash
            contains_array_format_changes?(value) # Recursively check nested hashes
          else
            false
          end
        end
      end

      # Refactored: Extracted helper `contains_meaningful_form_changes?`
      def should_ignore_configuration_change?(config_changes)
        return false unless config_changes.is_a?(Hash)

        # Get all the keys in the configuration changes
        config_keys = config_changes.keys.map(&:to_s)

        # Keys that typically contain form structure data we might want to ignore
        ignored_keys = %w[service_form task_form]

        # If any non-ignored keys are present, we should process the change
        return false unless config_keys.all? { |key| ignored_keys.include?(key) }

        # If only ignored keys are present, we check if they contain meaningful field changes
        !contains_meaningful_form_changes?(config_changes)
      end

      # New helper: Checks if the 'ignored' form configuration actually contains fields
      def contains_meaningful_form_changes?(config_changes)
        # Check task_form for fields
        if config_changes[:task_form] && config_changes[:task_form][:fields].is_a?(Hash)
          return true if config_changes[:task_form][:fields].any?
        end

        # Check service_form for fields
        if config_changes[:service_form] && config_changes[:service_form][:fields].is_a?(Hash)
          return true if config_changes[:service_form][:fields].any?
        end

        false
      end

      # Refactored: Simplified iteration and value extraction logic
      def process_email_configuration_array_changes(humanized_changes, config_changes)
        # Process email body and/or attachment changes: same "email body changed" message for either (aligned with process_email_configuration_changes)
        if config_changes[:email_body].is_a?(Array) && config_changes[:email_body].length == 2
          old_body = config_changes[:email_body][0]
          new_body = config_changes[:email_body][1]
        else
          current_body = @properties.dig(:configuration, :email_body)
          old_body = new_body = current_body
        end

        if old_body != new_body || attachment_ids_changed?(config_changes[:attachment_ids])
          old_body_sanitized = sanitize_html_content(old_body)
          new_body_sanitized = sanitize_html_content(new_body)
          old_body_sanitized = get_none_value if old_body_sanitized.blank?
          new_body_sanitized = get_none_value if new_body_sanitized.blank?
          humanized_changes << [I18n.t('journey_activities.modified_email_body', old_body: "<b>#{old_body_sanitized}</b>", new_body: "<b>#{new_body_sanitized}</b>")]
        end

        process_contact_array_change(humanized_changes, config_changes, :email_from,
                                     'journey_activities.modified_email_sender')

        # Process email_subject changes
        process_simple_array_change(humanized_changes, config_changes, :email_subject,
                                    'journey_activities.modified_email_subject', :old_subject, :new_subject)

        # Process email_to changes (array of contacts)
        process_contact_list_array_changes(
          humanized_changes,
          config_changes,
          :email_to,
          added: 'journey_activities.added_email_recipient',
          removed: 'journey_activities.removed_email_recipient',
          modified:'journey_activities.modified_email_to'
        )

        # Process email_cc changes (array of contacts)
        process_contact_list_array_changes(
          humanized_changes,
          config_changes,
          :email_cc,
          added: 'journey_activities.added_email_cc',
          removed: 'journey_activities.removed_email_cc',
          modified: 'journey_activities.modified_email_cc'
        )
      end

      def process_approval_configuration_array_changes(humanized_changes, config_changes)
        return unless config_changes.is_a?(Hash)

        append_approval_configuration_scalar_array_changes(humanized_changes, config_changes)
        process_approval_groups_array_changes(humanized_changes, config_changes[:approval_groups]) if config_changes[:approval_groups].is_a?(Hash)
      end

      def append_approval_configuration_scalar_array_changes(humanized_changes, config_changes)
        append_approval_group_type_pair_change(humanized_changes, config_changes)
        append_approval_action_pair_change(humanized_changes, config_changes)
        append_rejection_action_pair_change(humanized_changes, config_changes)
      end

      def append_approval_group_type_pair_change(humanized_changes, config_changes)
        pair = config_changes[:approval_group_type]
        return unless pair.is_a?(Array) && pair.length == 2

        old_id, new_id = pair
        return if old_id == new_id

        old_val = get_approval_group_type(old_id, 'approval_group_type')
        new_val = get_approval_group_type(new_id, 'approval_group_type')
        humanized_changes << [I18n.t('journey_activities.modify_approval_group_type', old_approval_group_type: old_val, new_approval_group_type: new_val)]
      end

      def append_approval_action_pair_change(humanized_changes, config_changes)
        pair = config_changes[:approval_action]
        return unless pair.is_a?(Array) && pair.length == 2

        old_id, new_id = pair
        return if old_id == new_id

        old_val = get_approval_action(old_id, 'approval_action')
        new_val = get_approval_action(new_id, 'approval_action')
        humanized_changes << [I18n.t('journey_activities.modify_approval_action', old_approval_action: old_val, new_approval_action: new_val)]
      end

      def append_rejection_action_pair_change(humanized_changes, config_changes)
        pair = config_changes[:rejection_action]
        return unless pair.is_a?(Array) && pair.length == 2

        old_id, new_id = pair
        return if old_id == new_id

        old_val = get_approval_action(old_id, 'rejection_action')
        new_val = get_approval_action(new_id, 'rejection_action')
        humanized_changes << [I18n.t('journey_activities.modify_rejection_action', old_rejection_action: old_val, new_rejection_action: new_val)]
      end

      def process_approval_groups_array_changes(humanized_changes, approval_groups_changes)
        return if approval_groups_changes.blank?

        approval_groups_changes.each do |group_key, group_data|
          next unless group_data.is_a?(Hash)

          old_group = build_group_from_array_changes(group_data, :old)
          new_group = build_group_from_array_changes(group_data, :new)
          old_name = old_group[:approval_group_name].presence
          new_name = new_group[:approval_group_name].presence
          group_name_from_key = group_key.to_s.presence

          append_approval_group_pair_changes(humanized_changes, old_group, new_group, old_name, new_name, group_name_from_key)
        end
      end

      def append_approval_group_pair_changes(humanized_changes, old_group, new_group, old_name, new_name, group_name_from_key)
        case approval_group_pair_change_kind(old_name, new_name, group_name_from_key)
        when :added
          append_added_approval_group_pair(humanized_changes, new_group, new_name)
        when :removed
          append_removed_approval_group_pair(humanized_changes, old_name)
        when :modified
          append_modified_approval_group_pair(humanized_changes, old_group, new_group)
        when :from_key
          append_approval_group_pair_changes_from_group_key(humanized_changes, old_group, new_group, group_name_from_key)
        else
          nil
        end
      end

      def approval_group_pair_change_kind(old_name, new_name, group_name_from_key)
        return :from_key if old_name.blank? && new_name.blank? && group_name_from_key.present?

        old_blank = old_name.blank?
        new_blank = new_name.blank?
        case [old_blank, new_blank]
        when [true, false] then :added
        when [false, true] then :removed
        when [false, false] then :modified
        else
          nil
        end
      end

      def append_added_approval_group_pair(humanized_changes, new_group, new_name)
        group_details = build_added_approval_group_details(new_group, new_name)
        humanized_changes << group_details
      end

      def append_removed_approval_group_pair(humanized_changes, old_name)
        humanized_changes << [I18n.t('journey_activities.removed_approval_group', group_name: old_name)]
      end

      def append_modified_approval_group_pair(humanized_changes, old_group, new_group)
        group_details = build_modified_approval_group_changes(old_group, new_group)
        humanized_changes << group_details if group_details.present?
      end

      def append_approval_group_pair_changes_from_group_key(humanized_changes, old_group, new_group, group_name_from_key)
        old_group[:approval_group_name] = group_name_from_key
        new_group[:approval_group_name] = group_name_from_key
        group_details = build_modified_approval_group_changes(old_group, new_group)
        humanized_changes << group_details if group_details.present?
      end

      def build_group_from_array_changes(group_data, index)
        idx = (index == (:old)) ? 0 : 1
        group_data.each_with_object({}) do |(key, value), out|
          if value.is_a?(Array) && value.length >= idx + 1
            out[key] = value[idx]
          elsif value.is_a?(Hash)
            out[key] = value.each_with_object({}) do |(k, v), h|
              h[k] = (v.is_a?(Array) && v.length >= idx + 1) ? v[idx] : v
            end
          end
        end.with_indifferent_access
      end

      def build_added_approval_group_details(new_group, group_name)
        group_changes = []
        group_changes << Array.wrap(approval_group_translation('set_approval_group_name', { group_name: group_name }) + ': ')

        approval_type = get_approval_group_info(new_group[:approval_type], 'approval_type', group_name, 'approval_groups')
        group_changes << Array.wrap(approval_group_translation('set_approval_type', approval_type: approval_type)) if approval_type.present?

        if new_group.dig(:approval_from, :id).present?
          email_from = get_approval_group_info(new_group[:approval_from][:id], 'approval_from', group_name, 'approval_groups')
          group_changes << Array.wrap(approval_group_translation('set_approval_from', approval_from: email_from))
        end

        approvers = approvers_from_array_format_group(new_group[:approvers], group_name)
        group_changes << Array.wrap(approval_group_translation('set_approvers', approvers: approvers)) if approvers.present?

        if new_group.key?(:is_default_template)
          group_changes << Array.wrap(new_group[:is_default_template] ? approval_group_translation('set_default_template') : approval_group_translation('unset_default_template'))
        end

        group_changes << Array.wrap(approval_group_translation('set_approval_subject', { subject: new_group[:approval_subject] })) if new_group[:approval_subject].present?
        group_changes << Array.wrap(approval_group_translation('set_approval_body', { email_body: sanitize_html_content(new_group[:approval_body]) })) if new_group[:approval_body].present?

        group_changes
      end

      def build_modified_approval_group_changes(old_group, new_group)
        group_name = new_group[:approval_group_name]
        group_changes = []
        group_changes.concat(build_modified_approval_group_heading_and_identity_changes(old_group, new_group, group_name))
        group_changes.concat(build_modified_approval_group_from_and_approvers_changes(old_group, new_group, group_name))
        group_changes.concat(build_modified_approval_group_template_and_email_changes(old_group, new_group))
        (group_changes.length > 1) ? group_changes : []
      end

      def build_modified_approval_group_heading_and_identity_changes(old_group, new_group, group_name)
        changes = []
        heading = I18n.exists?('journey_activities.modified_approval_group_heading') ?
          I18n.t('journey_activities.modified_approval_group_heading', group_name: group_name) :
          "Modified approval group <b>#{group_name}</b>"
        changes << Array.wrap(heading + ': ')

        if old_group[:approval_group_name] != new_group[:approval_group_name]
          changes << [I18n.t('journey_activities.modify_approval_group_name',
            old_group_name: old_group[:approval_group_name],
            new_group_name: new_group[:approval_group_name])]
        end

        if old_group[:approval_type] != new_group[:approval_type]
          old_type = get_approval_group_info(old_group[:approval_type], 'approval_type', group_name, 'approval_groups')
          new_type = get_approval_group_info(new_group[:approval_type], 'approval_type', group_name, 'approval_groups')
          changes << [I18n.t('journey_activities.modify_approval_type', old_approval_type: old_type, new_approval_type: new_type)]
        end
        changes
      end

      def build_modified_approval_group_from_and_approvers_changes(old_group, new_group, group_name)
        changes = []
        old_from_id = old_group.dig(:approval_from, :id)
        new_from_id = new_group.dig(:approval_from, :id)
        if old_from_id != new_from_id
          old_from = get_approval_group_info(old_from_id, 'approval_from', group_name, 'approval_groups')
          new_from = get_approval_group_info(new_from_id, 'approval_from', group_name, 'approval_groups')
          changes << [I18n.t('journey_activities.modify_approval_from', old_approval_from: old_from, new_approval_from: new_from)]
        end

        if approvers_in_model_format?(old_group[:approvers]) && approvers_in_model_format?(new_group[:approvers]) &&
           approval_approvers_changed?(old_group[:approvers], new_group[:approvers])
          old_approvers = format_approvers_for_compare(old_group[:approvers], group_name)
          new_approvers = format_approvers_for_compare(new_group[:approvers], group_name)
          changes << [I18n.t('journey_activities.modify_approvers', old_approvers: old_approvers, new_approvers: new_approvers)]
        elsif approvers_changed_in_array_format?(old_group[:approvers], new_group[:approvers])
          old_approvers = approvers_from_array_format_group(old_group[:approvers], group_name)
          new_approvers = approvers_from_array_format_group(new_group[:approvers], group_name)
          changes << [I18n.t('journey_activities.modify_approvers', old_approvers: old_approvers, new_approvers: new_approvers)]
        end
        changes
      end

      def build_modified_approval_group_template_and_email_changes(old_group, new_group)
        changes = []
        if old_group[:is_default_template] != new_group[:is_default_template]
          changes << [new_group[:is_default_template] ? I18n.t('journey_activities.set_default_template') : I18n.t('journey_activities.unset_default_template')]
        end

        if old_group[:approval_subject] != new_group[:approval_subject]
          old_subj = sanitize_html_content(old_group[:approval_subject]).presence || get_none_value
          new_subj = sanitize_html_content(new_group[:approval_subject]).presence || get_none_value
          changes << [I18n.t('journey_activities.modify_approval_subject', old_subject: old_subj, new_subject: new_subj)]
        end

        if old_group[:approval_body] != new_group[:approval_body]
          old_body = sanitize_html_content(old_group[:approval_body]).presence || get_none_value
          new_body = sanitize_html_content(new_group[:approval_body]).presence || get_none_value
          changes << [I18n.t('journey_activities.modify_approval_body', old_email_body: old_body, new_email_body: new_body)]
        end
        changes
      end

      def approvers_from_array_format_group(approvers_hash, group_name)
        return get_none_value if approvers_hash.blank?

        names = []
        approvers_hash = approvers_hash.with_indifferent_access
        %i[user stakeholder].each do |source|
          next if approvers_hash[source].blank?
          source_data = approvers_hash[source].with_indifferent_access
          id_key = (source == :user) ? :user_id : :source_id
          ids = source_data[id_key]
          next if ids.blank?
          ids = ids.values if ids.is_a?(Hash)
          arr = get_approver_group_info(ids, 'approvers', id_key.to_s, source.to_s, group_name, 'approval_groups')
          names.concat(Array(arr))
        end
        names.flatten.compact.uniq.reject { |n| n == get_none_value }.join(', ').presence || get_none_value
      end

      def attachment_ids_changed?(attachment_ids_data)
        attachment_ids_data.is_a?(Hash) && attachment_ids_data.present?
      end

      # New helper: Processes single contact ID changes in config array format (e.g., email_from)
      def process_contact_array_change(humanized_changes, config_changes, key, i18n_key)
        contact_data = config_changes[key]
        return unless contact_data.is_a?(Hash) && contact_data[:id].is_a?(Array) && contact_data[:id].length == 2

        old_from_id = contact_data[:id][0]
        new_from_id = contact_data[:id][1]

        return if old_from_id == new_from_id

        old_from = get_email_contact_name(old_from_id, key)
        new_from = get_email_contact_name(new_from_id, key)
        humanized_changes << [I18n.t(i18n_key, old_sender: "<b>#{old_from}</b>", new_sender: "<b>#{new_from}</b>")]
      end

      # New helper: Processes multiple contact ID changes in config hash format (e.g., email_to, email_cc)
      def process_contact_list_array_changes(humanized_changes, config_changes, key, i18n_keys)
        contact_list_data = config_changes[key]
        return unless contact_list_data.is_a?(Hash)

        removed_contacts = []
        added_contacts = []
        contact_list_data.each do |_contact_id, contact_data|
          next unless contact_data.is_a?(Hash)

          old_contact, new_contact = extract_contact_changes(contact_data, key)
          next if old_contact.nil? || new_contact.nil?
          next if old_contact == new_contact

          if old_contact == get_none_value
            added_contacts << new_contact
          else
            removed_contacts << old_contact
          end
        end

        add_contact_change_message(humanized_changes, i18n_keys[:added], added_contacts)
        add_contact_change_message(humanized_changes, i18n_keys[:removed], removed_contacts)
      end

      def add_contact_change_message(humanized_changes, translation_key, contacts)
        return if contacts.blank?
        contacts_str = contacts.join(", ")
        humanized_changes << [
          I18n.t(
            translation_key,
            recipient: contacts_str,
            cc_recipient: contacts_str
          )
        ]
      end

      def extract_contact_changes(contact_data, key)
        if contact_data[:id].is_a?(Array) && contact_data[:id].length == 2
          extract_contact_changes_from_id(contact_data[:id], key)
        elsif contact_data[:email].is_a?(Array) && contact_data[:email].length == 2
          extract_contact_changes_from_email(contact_data[:email])
        else
          [nil, nil]
        end
      end

      def extract_contact_changes_from_id(id_array, key)
        old_id, new_id = id_array
        return [nil, nil] if old_id == new_id

        [get_email_contact_name(old_id, key), get_email_contact_name(new_id, key)]
      end

      def extract_contact_changes_from_email(email_array)
        old_contact, new_contact = email_array
        return [nil, nil] if old_contact == new_contact

        [
          old_contact.nil? ? get_none_value : old_contact,
          new_contact.nil? ? get_none_value : new_contact
        ]
      end

      def get_stakeholder_name(stakeholder_id)
        return get_none_value if stakeholder_id.blank?

        # --- Check associations first ---
        associations = @entry.dig(:content, :associations)&.with_indifferent_access
        stakeholder = associations&.dig(:stakeholders, stakeholder_id.to_s)
        return stakeholder[:title] if stakeholder&.key?(:title)

        # --- Fallback: check additional_properties ---
        additional_properties = @entry.dig(:content, :additional_properties)&.with_indifferent_access
        additional_properties&.dig(:stakeholders, stakeholder_id.to_s, :title) || get_none_value
      end

      def attribute_translation(key)
        translation_key = "journey_activities.attributes.#{key}"
        I18n.exists?(translation_key) ? I18n.t(translation_key) : key.to_s.humanize
      end

      def approval_group_translation(key, options = {})
        translation_key = "journey_activities.#{key}"
        I18n.exists?(translation_key) ? I18n.t(translation_key, **options) : key.to_s.humanize
      end

      def process_approval_configuration_changes(humanized_changes, previous_val, new_val)
        if previous_val[:approval_group_type] != new_val[:approval_group_type]
          old_value = get_approval_group_type(previous_val[:approval_group_type], "approval_group_type")
          new_value = get_approval_group_type(new_val[:approval_group_type], "approval_group_type")
          humanized_changes << [I18n.t('journey_activities.modify_approval_group_type', old_approval_group_type: old_value, new_approval_group_type: new_value)]
        end

        # Compare approval action changes
        if previous_val[:approval_action] != new_val[:approval_action]
          old_value = get_approval_action(previous_val[:approval_action], "approval_action")
          new_value = get_approval_action(new_val[:approval_action], "approval_action")
          humanized_changes << [I18n.t('journey_activities.modify_approval_action', old_approval_action: old_value, new_approval_action: new_value)]
        end

        # Compare rejection action changes
        if previous_val[:rejection_action] != new_val[:rejection_action]
          old_value = get_approval_action(previous_val[:rejection_action], "rejection_action")
          new_value = get_approval_action(new_val[:rejection_action], "rejection_action")
          humanized_changes << [I18n.t('journey_activities.modify_rejection_action', old_rejection_action: old_value, new_rejection_action: new_value)]
        end

        compare_approval_groups_change(humanized_changes, previous_val, new_val)
      end

      def compare_approval_groups_change(humanized_changes, previous_val, new_val)
        old_groups = Array(previous_val[:approval_groups]).compact
        new_groups = Array(new_val[:approval_groups]).compact
        return if old_groups == new_groups

        old_by_name = old_groups.index_by { |g| g[:approval_group_name].to_s }
        new_by_name = new_groups.index_by { |g| g[:approval_group_name].to_s }
        old_names = old_by_name.keys.to_set
        new_names = new_by_name.keys.to_set

        (old_names - new_names).each do |name|
          group_name = old_by_name[name][:approval_group_name]
          humanized_changes << [I18n.t('journey_activities.removed_approval_group', group_name: group_name)]
        end

        (new_names - old_names).each do |name|
          group = new_by_name[name]
          group_details = build_added_approval_group_details(group, group[:approval_group_name])
          humanized_changes << group_details
        end

        (old_names & new_names).each do |name|
          old_group = old_by_name[name]
          new_group = new_by_name[name]
          group_details = build_modified_approval_group_changes(old_group, new_group)
          humanized_changes << group_details if group_details.present?
        end
      end

      def approvers_in_model_format?(approvers)
        return true if approvers.blank?
        return false unless approvers.is_a?(Array)

        approvers.all? { |a| a.is_a?(Hash) && (a.key?(:source) || a.key?('source')) }
      end

      def approvers_in_array_format?(approvers)
        return false if approvers.blank?
        return false unless approvers.is_a?(Hash)

        approvers = approvers.with_indifferent_access
        approvers.key?(:user) || approvers.key?(:stakeholder)
      end

      def approvers_changed_in_array_format?(old_approvers, new_approvers)
        return false unless approvers_in_array_format?(old_approvers) && approvers_in_array_format?(new_approvers)

        extract_array_format_approver_ids(old_approvers) != extract_array_format_approver_ids(new_approvers)
      end

      def extract_array_format_approver_ids(approvers_hash)
        return {} if approvers_hash.blank?

        approvers_hash = approvers_hash.with_indifferent_access
        out = {}
        %i[user stakeholder].each do |source|
          next if approvers_hash[source].blank?

          source_data = approvers_hash[source].with_indifferent_access
          id_key = (source == :user) ? :user_id : :source_id
          ids = source_data[id_key]
          next if ids.blank?

          ids = ids.values if ids.is_a?(Hash)
          out[source] = Array(ids).sort
        end
        out
      end

      def approval_approvers_changed?(old_approvers, new_approvers)
        old_approvers = Array(old_approvers || [])
        new_approvers = Array(new_approvers || [])
        return true if old_approvers.length != new_approvers.length

        old_sigs = old_approvers.map { |approver| approver_signature(approver) }.sort
        new_sigs = new_approvers.map { |approver| approver_signature(approver) }.sort
        old_sigs != new_sigs
      end

      def approver_signature(approver)
        approver = approver.respond_to?(:with_indifferent_access) ? approver.with_indifferent_access : approver
        source = approver[:source]
        ids = approver_ids_for_signature(approver, source)
        [source, Array(ids).sort].join(':')
      end

      def approver_ids_for_signature(approver, source)
        case source.to_s.upcase
        when 'USER' then approver[:user_id]
        when 'AGENT_GROUP', 'REQUESTER_GROUP' then approver[:group_id]
        when 'STAKEHOLDER' then approver[:source_id]
        else approver[:source_id] || approver[:user_id] || approver[:group_id]
        end
      end

      def format_approvers_for_compare(approvers, group_name)
        return get_none_value if approvers.blank?

        process_approvers(approvers, 'approvers', group_name, 'approval_groups')
      end

      def process_email_configuration_changes(humanized_changes, old_config, new_config)
        # Handle email_from changes
        if old_config[:email_from] != new_config[:email_from]
          old_sender = get_email_sender_name(old_config[:email_from])
          new_sender = get_email_sender_name(new_config[:email_from])
          humanized_changes << [I18n.t('journey_activities.modified_email_sender', old_sender: "<b>#{old_sender}</b>", new_sender: "<b>#{new_sender}</b>")]
        end

        # Handle email_to changes
        process_email_recipients_changes(humanized_changes, old_config[:email_to], new_config[:email_to])

        # Handle email_cc changes
        process_email_cc_changes(humanized_changes, old_config[:email_cc], new_config[:email_cc])

        # Handle email_subject changes
        if old_config[:email_subject] != new_config[:email_subject]
          humanized_changes << [I18n.t('journey_activities.modified_email_subject',
            old_subject: old_config[:email_subject],
            new_subject: new_config[:email_subject])]
        end

        # Handle email_body changes
        return unless old_config[:email_body] != new_config[:email_body] || old_config[:attachment_ids] != new_config[:attachment_ids]

        old_body = sanitize_html_content(old_config[:email_body])
        new_body = sanitize_html_content(new_config[:email_body])
        humanized_changes << [I18n.t('journey_activities.modified_email_body_content',
            old_body: "<b>#{old_body}</b>",
            new_body: "<b>#{new_body}</b>")]

      end

      def process_email_recipients_changes(humanized_changes, old_recipients, new_recipients)
        old_recipients = Array(old_recipients || [])
        new_recipients = Array(new_recipients || [])

        added_recipients = new_recipients - old_recipients
        removed_recipients = old_recipients - new_recipients

        added_recipients.each do |recipient|
          recipient_name = get_recipient_name(recipient)
          humanized_changes << [I18n.t('journey_activities.added_email_recipient', recipient: recipient_name)]
        end

        removed_recipients.each do |recipient|
          recipient_name = get_recipient_name(recipient)
          humanized_changes << [I18n.t('journey_activities.removed_email_recipient', recipient: recipient_name)]
        end
      end

      def process_email_cc_changes(humanized_changes, old_cc, new_cc)
        old_cc = Array(old_cc || [])
        new_cc = Array(new_cc || [])

        added_cc = new_cc - old_cc
        removed_cc = old_cc - new_cc

        if added_cc.any?
          cc_names = added_cc.map { |cc| get_recipient_name(cc) }.join(', ')
          humanized_changes << [I18n.t('journey_activities.added_email_cc', cc_recipient: cc_names)]
        end

        return unless removed_cc.any?

        cc_names = removed_cc.map { |cc| get_recipient_name(cc) }.join(', ')
        humanized_changes << [I18n.t('journey_activities.removed_email_cc', cc_recipient: cc_names)]

      end

      def process_task_configuration_changes(humanized_changes, old_config, new_config)
        # Handle task title changes
        if old_config[:title] != new_config[:title]
          humanized_changes << [I18n.t('journey_activities.modified_task_title',
            old_title: "<b>#{old_config[:title]}</b>",
            new_title: "<b>#{new_config[:title]}</b>")]
        end

        # Handle task description changes
        if old_config[:description] != new_config[:description]
          humanized_changes << [I18n.t('journey_activities.modified_task_description',
            old_description: "<b>#{old_config[:description]}</b>",
            new_description: "<b>#{new_config[:description]}</b>")]
        end

        # Handle due date changes
        if old_config[:due_date] != new_config[:due_date]
          old_due_date = format_due_date(old_config[:due_date])
          new_due_date = format_due_date(new_config[:due_date])
          humanized_changes << [I18n.t('journey_activities.modified_due_date',
            old_due_date: "<b>#{old_due_date}</b>",
            new_due_date: "<b>#{new_due_date}</b>")]
        end

        # Handle stakeholder changes
        return unless old_config[:stakeholder_id] != new_config[:stakeholder_id]

        old_stakeholder = get_stakeholder_name(old_config[:stakeholder_id])
        new_stakeholder = get_stakeholder_name(new_config[:stakeholder_id])
        humanized_changes << [I18n.t('journey_activities.modified_stakeholder',
            old_stakeholder: "<b>#{old_stakeholder}</b>",
            new_stakeholder: "<b>#{new_stakeholder}</b>")]

      end

      def get_email_sender_name(sender_data)
        return get_none_value if sender_data.blank?

        if sender_data.is_a?(Hash)
          # Look up sender name from additional_changes or associations
          sender_id = sender_data[:id] || sender_data['id']
          if sender_id.present?
            # Try to get from additional_changes first
            additional_changes = @entry.dig(:content, :additional_changes)
            return additional_changes[:email_from][sender_id.to_s][:value] if additional_changes&.dig(:email_from, sender_id.to_s, :value)

            # Fallback to associations
            sender_info = @associations&.dig(:email_from, sender_id.to_s)
            return sender_info[:name] if sender_info&.dig(:name)
          end
        end

        get_none_value
      end

      # Refactored: Simplified with lookup array and `dig`
      def get_recipient_name(recipient_data)
        return get_none_value unless recipient_data.is_a?(Hash)

        recipient_id = recipient_data[:id] || recipient_data['id']
        return get_none_value if recipient_id.blank?

        recipient_id_s = recipient_id.to_s

        # Lookup order: additional_changes, then associations
        lookup_paths = [
          [:content, :additional_changes, :email_to, recipient_id_s, :value],
          [:content, :additional_changes, :email_cc, recipient_id_s, :value],
          [:content, :associations, :email_to, recipient_id_s, :name],
          [:content, :associations, :email_cc, recipient_id_s, :name]
        ]

        lookup_paths.each do |path|
          value = @entry.dig(*path)
          return value if value.present?
        end

        get_none_value
      end

      def format_due_date(due_date_data)
        return get_none_value if due_date_data.blank?

        if due_date_data.is_a?(Hash)
          days = due_date_data[:days] || due_date_data['days']
          operator = due_date_data[:operator] || due_date_data['operator']
          time = due_date_data[:time] || due_date_data['time']
          time_12h = Time.strptime(time, "%H:%M").strftime("%I:%M %p")
          field_name = format_due_date_field_name(due_date_data)
          case operator
          when 'before'
            I18n.t('journey_activities.set_due_date_before', days: days, field_name: field_name, time: time_12h)
          when 'after'
            I18n.t('journey_activities.set_due_date_after', days: days, field_name: field_name, time: time_12h)
          when 'on'
            I18n.t('journey_activities.set_due_date_on', field_name: field_name, time: time_12h)
          else
            due_date_data.to_s
          end
        else
          due_date_data.to_s
        end
      end

      def process_activity_form_field_changes(humanized_changes, change_configuration)
        # Process form field changes for activity forms
        return if change_configuration.blank?

        # Check for task form field changes
        return unless change_configuration[:task_form] && change_configuration[:task_form][:fields].present?

        # Get the complete field data from additional_changes
        additional_changes = @entry.dig(:content, :additional_changes)

        # Fixed: Style/IfUnlessModifier and Layout/TrailingWhitespace
        return unless additional_changes && additional_changes[:form] && additional_changes[:form][:fields]

        field_properties = additional_changes[:form][:fields]

        # Process the field changes
        process_activity_field_changes(humanized_changes, change_configuration[:task_form][:fields], field_properties)
      end

      # Refactored: Simplified conditional logic and value extraction
      def process_activity_field_changes(humanized_changes, field_changes, field_properties)

        field_changes.each do |field_id, field_data|
          next unless field_data.is_a?(Hash)

          if field_addition?(field_data)
            actual_field_label = extract_new_value(field_data, :label)
            next if actual_field_label == 'ACTIVITY_FORM'
            actual_field_name = extract_new_value(field_data, :name)
            complete_field_data = find_complete_field_data(field_properties, actual_field_name)

            next unless complete_field_data

            process_activity_field_addition(humanized_changes, field_id, complete_field_data)
          elsif field_deletion?(field_data)
            process_activity_field_deletion(humanized_changes, field_id, field_data)
          elsif field_modification?(field_data)
            process_activity_field_modification(humanized_changes, field_id, field_data, field_properties)
          else
            next
          end
        end
      end

      def process_activity_field_addition(humanized_changes, field_name, field_data)

        # Get field label
        field_label = extract_new_value(field_data, :label) || field_name

        humanized_changes << [I18n.t('journey_activities.added_field_to_activity_form', field_name: field_label)]

        # Process field properties
        process_activity_field_properties(humanized_changes, field_data)

        # Process field_options (conditions, data_source, etc.)
        process_field_options_if_present(humanized_changes, field_data)
      end

      # Refactored: Extracted case logic to helper to reduce complexity
      def process_activity_field_properties(humanized_changes, field_data)

        # Properties to ignore (technical/internal properties that aren't meaningful to users)
        ignore_properties = %w[
          reference regex name field_options internal custom nodegroup_skip
          column_type_blob column_name derived builder validatable encrypted
          id account_id position type form_id deleted editable created_at
          updated_at parent
        ]

        # Process field properties
        field_data.each do |property, value|
          next if value.nil?
          next if ignore_properties.include?(property.to_s)
          data = value
          data = value[1] if value.is_a?(Array) && value.length == 2
          process_single_field_property(humanized_changes, property.to_s, data)
        end
      end

      # New helper to reduce complexity of process_activity_field_properties
      def process_single_field_property(humanized_changes, property, value)
        case property
        when TransformerConstants::FIELD_PROPERTY_LABEL
          humanized_changes << [I18n.t('journey_activities.set_field_label', label: value)]
        when TransformerConstants::FIELD_PROPERTY_REQUIRED
          return if value.nil?
          key = "journey_activities.set_mandatory_field_#{value ? 'true' : 'false'}"
          humanized_changes << [I18n.t(key)]
        when TransformerConstants::FIELD_PROPERTY_PLACEHOLDER
          humanized_changes << [I18n.t('journey_activities.set_placeholder', value: value)] if value.present?
        when TransformerConstants::FIELD_PROPERTY_HINT
          humanized_changes << [I18n.t('journey_activities.set_hint', hint: value)] if value.present?
        end
      end

      def process_activity_field_deletion(humanized_changes, field_name, field_data)
        # For now, just log the deletion - can be expanded later if needed
      end

      def process_activity_field_modification(humanized_changes, field_name, field_data, field_properties)
        process_field_modification_common(humanized_changes, field_name, field_data, field_properties, form_type: :activity)
      end

      def process_child_activities_change(humanized_changes, previous_val, new_val)
        return unless new_val.is_a?(Hash)

        # Process each child activity change
        new_val.each do |activity_id, activity_changes|
          next unless activity_changes.is_a?(Hash)

          # Check if activity is being deleted (all values going to null)
          activity_name = extract_activity_name_from_changes(activity_changes, activity_id)

          if activity_name.present?
            # Activity is being removed
            humanized_changes << [I18n.t('journey_activities.deleted_activity', activity_name: activity_name)]
          else
            # Activity is being added or modified - could add handling here if needed
            log_debug("Child activity #{activity_id} added or modified")
          end
        end
      end

      def extract_activity_name_from_changes(activity_changes, activity_id)
        Rails.logger.info "Activity#extract_activity_name_from_changes: activity_id=#{activity_id}, activity_changes keys=#{activity_changes.keys.inspect}"

        # Try to get name from changes array format [old_value, new_value]
        name_array = activity_changes[:name] || activity_changes['name']
        Rails.logger.info "Activity#extract_activity_name_from_changes: name_array=#{name_array.inspect}"

        if name_array.is_a?(Array) && name_array.length == 2
          activity_name = name_array[0] # Old value (before deletion)
          Rails.logger.info "Activity#extract_activity_name_from_changes: Found name from changes array: #{activity_name}"
          return activity_name
        end

        # Fallback: get from additional_properties
        activities = @entry.dig(:content, :additional_properties, :activities)
        Rails.logger.info "Activity#extract_activity_name_from_changes: activities from additional_properties=#{activities.present? ? activities.keys.inspect : 'nil'}"

        if activities.present?
          activity = activities[activity_id.to_s] || activities[activity_id.to_s.to_sym]
          if activity&.dig(:name)
            Rails.logger.info "Activity#extract_activity_name_from_changes: Found name from additional_properties: #{activity[:name]}"
            return activity[:name]
          end
        end

        # Last resort: use activity_id
        Rails.logger.info "Activity#extract_activity_name_from_changes: Using activity_id as fallback: #{activity_id}"
        activity_id.to_s
      end
    end
  end
end
