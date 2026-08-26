# frozen_string_literal: true
require 'json'
require_relative 'audit_log_helpers'
require_relative 'field_options_helpers'
require_relative 'form_field_helpers'

module AuditLog
  module Transformers
    class Journey < AuditLog::Transformers::ModuleTransformer
      include AuditLogHelpers
      include FieldOptionsHelpers
      include FormFieldHelpers

      IGNORE_KEYS = Set.new(COMMON_IGNORE_KEYS + [TransformerConstants::JOURNEY_ID] + %w[clone display_id]).freeze
      POSITION_KEYS = %w[position label].freeze
      METADATA_KEYS = %w[id account_id form_id type column_name created_at updated_at].freeze

      # Field type mappings - using constants and translations

      def humanize_create(humanized_changes)
        # Add journey type and description
        add_journey_type(humanized_changes)
        add_journey_description(humanized_changes)

        # Process journey settings changes
        changes = @entry.dig(:content, :changes) || {}
        process_journey_settings_change(humanized_changes, nil, changes['journey_settings']) if changes['journey_settings'].present?

        # Process additional changes (form fields, etc.)
        process_additional_changes(humanized_changes)

        # Process initiator changes
        process_initiator_changes(humanized_changes, changes)
      end

      def humanize_update(humanized_changes, changes)
        return [] if should_skip_update?(changes)

        Rails.logger.debug "Processing journey changes: #{changes.keys.join(', ')}"

        # Check if there are meaningful changes
        has_meaningful_changes = meaningful_journey_changes?(changes)

        if has_meaningful_changes
          # Add main journey update message
          journey_name = @properties[:name]
          humanized_changes.unshift([I18n.t('journey_activities.updated_the_journey', journey_name: journey_name)])
        end

        # Process journey settings changes
        journey_settings = changes['journey_settings'] || changes[:journey_settings]
        Rails.logger.debug "Journey: Checking for journey_settings. Present: #{journey_settings.present?}"
        Rails.logger.debug "Journey: Changes keys: #{changes.keys}"
        Rails.logger.debug "Journey: journey_settings data: #{journey_settings.inspect}" if journey_settings.present?

        # Process journey settings if present
        process_journey_settings_change(humanized_changes, nil, journey_settings) if journey_settings.present?

        # Process other changes
        process_changes(humanized_changes, changes)
        process_additional_changes(humanized_changes)
        process_initiator_changes(humanized_changes, changes)
      end

      def transform
        transformed_data = super
        return if transformed_data.blank?
        # Journey transformer uses id from properties (via object_id) for URL construction
        # The base transformer already sets object_id from properties[:id], which the frontend uses
        # Frontend code: var id = data.object_id; url uses #{id} for journey type
        # Also add journey_id for consistency with other transformers
        # Use journey_id from properties if present, otherwise use id (journey's own id)
        journey_id = @properties[:journey_id] || @properties[:id]
        transformed_data[:journey_id] = journey_id if journey_id
        transformed_data
      end

      def object_name(properties)
        properties[:name]
      end

      def object_linkable?
        true
      end

      def always_add_update_message?
        false
      end

      private

      # Consolidated helper methods
      def meaningful_journey_changes?(changes)
        # Check for journey_settings with meaningful changes
        journey_settings = changes['journey_settings'] || changes[:journey_settings]
        if journey_settings.present?
          # Only consider manage_journey_request changes as meaningful (ignore phase changes)
          manage_request = journey_settings[:manage_journey_request] || journey_settings['manage_journey_request']
          return true if manage_request.present?
        end

        # Check for other meaningful changes (non-journey_settings)
        meaningful_keys = changes.keys - ['journey_settings', :journey_settings]
        return true if meaningful_keys.any?

        # Check for additional_changes
        additional_changes = @entry.dig(:content, :additional_changes)
        return true if additional_changes&.dig(:form, :fields)

        Rails.logger.debug "Journey: has_meaningful_journey_changes: false"
        false
      end

      def should_skip_update?(changes)
        result = version_only_update?(changes) || invalid_status_change?(changes)
        result
      end

      def version_only_update?(changes)
        return false unless changes.empty?

        additional_changes = @entry.dig(:content, :additional_changes)
        additional_properties = @entry.dig(:content, :additional_properties)

        # Check if additional_changes only contains form version changes
        if additional_changes&.keys == [:form]
          form_changes = additional_changes[:form]
          return form_changes&.keys == [:version]
        end

        # Check if additional_properties only contains form version changes
        if additional_properties&.keys == [:form]
          form_properties = additional_properties[:form]
          return form_properties&.keys == [:version]
        end

        false
      end

      def invalid_status_change?(changes)
        status_change = changes['status'] || changes[:status]
        return false unless status_change.is_a?(Array) && status_change.length == 2

        old_status, new_status = status_change

        # Skip DRAFT_WITH_VERSION_BUMP status changes (created draft version)
        if old_status.to_s.casecmp(TransformerConstants::STATUS_DRAFT_WITH_VERSION_BUMP).zero?
          Rails.logger.debug "Journey: Skipping DRAFT_WITH_VERSION_BUMP status change"
          return true
        end

        # Skip other invalid status changes
        result = ![TransformerConstants::STATUS_PUBLISHED, TransformerConstants::STATUS_DRAFT, TransformerConstants::STATUS_DISABLED, TransformerConstants::STATUS_DELETED].map(&:upcase).include?(new_status.to_s.upcase)
        result
      end

      def add_journey_type(humanized_changes)
        return if @properties[:journey_type_id].blank?

        journey_type = get_journey_type_name(@properties[:journey_type_id])
        add_message(humanized_changes, 'journey_activities.set_journey_type', { journey_type: journey_type })
      end

      def add_journey_description(humanized_changes)
        add_conditional_message(humanized_changes, @properties[:description].present?,
          'journey_activities.set_journey_description', { description: @properties[:description] })
      end

      def add_main_message(humanized_changes, initial_count)
        return unless humanized_changes.length > initial_count

        journey_name = @properties[:name]
        if settings_only_change?
          humanized_changes.unshift([I18n.t('journey_activities.updated_settings_for_journey', journey_name: journey_name)])
        else
          humanized_changes.unshift([I18n.t('journey_activities.updated_the_journey', journey_name: journey_name)])
        end
      end

      def settings_only_change?
        @settings_only_change ||= false
      end

      # Consolidated change processing
      def process_changes(humanized_changes, changes)
        return if changes.blank?

        changes.each do |attribute, state_change|
          next unless should_process?(attribute, state_change)

          previous_val = get_value_or_default(state_change[0])
          new_val = get_value_or_default(state_change[1])
          process_attribute_change(humanized_changes, attribute, previous_val, new_val)
        end
      end

      def ignore_keys
        IGNORE_KEYS
      end

      def process_attribute_change(humanized_changes, attribute, previous_val, new_val)
        case attribute.to_s.downcase
        when TransformerConstants::FIELD_NAME
          process_simple_change(humanized_changes, previous_val, new_val, 'journey_activities.modified_journey_name',
            old_name: previous_val, new_name: new_val)
        when TransformerConstants::FIELD_DESCRIPTION
          process_simple_change(humanized_changes, previous_val, new_val, 'journey_activities.modified_journey_description',
            old_description: previous_val, new_description: new_val)
        when TransformerConstants::FIELD_STATUS
          process_status_change(humanized_changes, previous_val, new_val)
        when TransformerConstants::FIELD_JOURNEY_SETTINGS
          process_journey_settings_change(humanized_changes, previous_val, new_val)
        else
          attribute_name = attribute_translation(attribute)
          add_bold_message(humanized_changes, 'journey_activities.modified_property_value',
            property_name: attribute_name, old_value: previous_val, new_value: new_val)
        end
      end

      # Consolidated status processing
      def process_status_change(humanized_changes, previous_val, new_val)
        journey_name = @properties[:name]
        status_key = TransformerConstants::STATUS_ACTION_MAP[new_val.to_s.upcase]

        Rails.logger.debug "Journey: Processing status change - previous: #{previous_val}, new: #{new_val}, status_key: #{status_key}"

        add_conditional_message(humanized_changes, status_key.present?,
          "journey_activities.#{status_key}", { journey_name: journey_name })
      end

      # Consolidated journey settings processing
      def process_journey_settings_change(humanized_changes, previous_val, new_val)
        Rails.logger.debug "Journey: process_journey_settings_change called with new_val: #{new_val.inspect}"
        return unless new_val.is_a?(Hash)

        Rails.logger.debug "Journey: Processing journey settings change with keys: #{new_val.keys}"

        # Add journey settings specific message only if there are meaningful changes
        journey_name = @properties[:name]

        # Check if there are meaningful changes to process
        manage_request = new_val[:manage_journey_request] || new_val['manage_journey_request']
        has_meaningful_changes = manage_request.present?

        if has_meaningful_changes
          Rails.logger.debug "Journey: Adding journey settings message for: #{journey_name}"
          humanized_changes << [I18n.t('journey_activities.updated_journey_settings', journey_name: journey_name)]
        end

        # Process manage_journey_request changes only (ignore phase changes)
        # Handle both string and symbol keys
        Rails.logger.debug "Journey: manage_request present: #{manage_request.present?}"
        Rails.logger.debug "Journey: manage_request data: #{manage_request.inspect}" if manage_request.present?

        if manage_request.present?
          manage_request = manage_request.with_indifferent_access
          process_manage_journey_request_change(humanized_changes, manage_request)
        end

        # Process manage_permissions changes (independent of manage_request)
        manage_permissions = new_val[:manage_permissions] || new_val['manage_permissions']
        process_manage_permissions_change(humanized_changes, manage_permissions) if manage_permissions.present?
      end

      def process_manage_journey_request_change(humanized_changes, manage_request)
        if field_addition?(manage_request)
          property_set_message(humanized_changes, :subject, extract_value_from_change_array(manage_request[:subject]))
          property_set_message(humanized_changes, :assigned_group,  extract_value_from_change_array(manage_request[:assigned_group]))
          property_set_message(humanized_changes, :assigned_workspace,  extract_value_from_change_array(manage_request[:assigned_workspace]))
        else
          process_array_change(manage_request, :subject, 'journey_activities.modified_journey_request_subject',
                               :old_subject, :new_subject, humanized_changes)
          process_array_change(manage_request, :assigned_group, 'journey_activities.modified_journey_request_assigned_group',
                               :old_group, :new_group, humanized_changes, :get_agent_group_name)
          process_array_change(manage_request, :assigned_workspace, 'journey_activities.modified_journey_request_assigned_workspace',
                               :old_workspace, :new_workspace, humanized_changes, :get_workspace_name)
        end
      end

      def process_array_change(data, key, translation_key, old_key, new_key, humanized_changes, name_resolver = nil)
        Rails.logger.debug "Journey: process_array_change called for key: #{key}, data: #{data.inspect}"

        field_data = data[key] || data[key.to_s]
        Rails.logger.debug "Journey: field_data for #{key}: #{field_data.inspect}"

        return unless field_data.is_a?(Array)

        if field_data.length == 2
          process_two_value_array_change(humanized_changes, field_data, key, translation_key, old_key, new_key, name_resolver)
        elsif field_data.length > 2
          process_multiple_value_array_change(humanized_changes, field_data, key, translation_key, name_resolver)
        end
      end

      def process_two_value_array_change(humanized_changes, field_data, key, translation_key, old_key, new_key, name_resolver)
        old_val, new_val = field_data
        Rails.logger.debug "Journey: Processing #{key} change: #{old_val} -> #{new_val}"
        return if old_val == new_val

        old_name = (name_resolver && old_val.present?) ? send(name_resolver, old_val) : old_val
        new_name = (name_resolver && new_val.present?) ? send(name_resolver, new_val) : new_val
        Rails.logger.debug "Journey: Resolved names for #{key} - old: #{old_name}, new: #{new_name}"

        case [old_val.present?, new_val.present?]
        when [false, true] # Set new value
          handle_set_change(humanized_changes, key, translation_key, old_key, new_key, new_name)
        when [true, false] # Remove value
          handle_remove_change(humanized_changes, key, translation_key, old_key, new_key, old_name)
        when [true, true] # Modify existing value
          Rails.logger.debug "Journey: MODIFY message for #{key}: #{translation_key}"
          add_bold_message(humanized_changes, translation_key, { old_key => old_name, new_key => new_name })
        end
      end

      def handle_set_change(humanized_changes, key, translation_key, old_key, new_key, new_name)
        set_translation_key = get_set_translation_key(translation_key)
        Rails.logger.debug "Journey: SET message for #{key}: #{set_translation_key}"
        if set_translation_key
          add_translation_message(humanized_changes, set_translation_key, new_name)
        else
          add_bold_message(humanized_changes, translation_key, { old_key => 'None', new_key => new_name })
        end
      end

      def handle_remove_change(humanized_changes, key, translation_key, old_key, new_key, old_name)
        set_translation_key = get_set_translation_key(translation_key)
        Rails.logger.debug "Journey: REMOVE message for #{key}: #{set_translation_key}"
        if set_translation_key
          add_translation_message(humanized_changes, set_translation_key, 'None', true)
        else
          add_bold_message(humanized_changes, translation_key, { old_key => old_name, new_key => 'None' })
        end
      end

      def process_multiple_value_array_change(humanized_changes, field_data, key, translation_key, name_resolver)
        Rails.logger.debug "Journey: Processing multiple values for #{key}: #{field_data.inspect}"
        names = field_data.filter_map { |val| name_resolver ? send(name_resolver, val) : val }
        set_translation_key = get_set_translation_key(translation_key)

        if set_translation_key
          add_translation_message(humanized_changes, set_translation_key, names.join(', '))
        else
          # Fallback to modified message (assuming a modification from 'None')
          add_bold_message(humanized_changes, translation_key, { old_key: 'None', new_key: names.join(', ') })
        end
      end

      def add_translation_message(humanized_changes, translation_key, value, is_remove = false)
        # Use the correct key names for different translation keys
        if translation_key.include?('agent_group')
          add_bold_message(humanized_changes, translation_key, { group_name: value })
        elsif translation_key.include?('workspace')
          add_bold_message(humanized_changes, translation_key, { workspace_name: value })
        else
          # For other translation keys, determine the correct key name
          key_name = is_remove ? :old_key : :new_key # If it's a 'remove' (new value is 'None'), the key should be old_key for the translation to work correctly.
          add_bold_message(humanized_changes, translation_key, { key_name => value })
        end
      end

      def get_set_translation_key(modified_key)
        case modified_key
        when 'journey_activities.modified_journey_request_subject'
          nil  # Always use modified message for subject
        when 'journey_activities.modified_journey_request_assigned_group'
          'journey_activities.set_agent_group_for_requests'
        when 'journey_activities.modified_journey_request_assigned_workspace'
          'journey_activities.set_workspace_for_requests'
        else
          nil
        end
      end

      def process_manage_permissions_change(humanized_changes, manage_permissions)
        return if manage_permissions.blank?

        phase_data = manage_permissions[:phase] || manage_permissions['phase']
        return unless phase_data&.dig(:activities) || phase_data&.dig('activities')

        activities = phase_data[:activities] || phase_data['activities']
        process_phase_activities_change(humanized_changes, activities)
      end

      def process_phase_activities_change(humanized_changes, activities_changes)
        activities_changes.each do |_activity_id, activity_data|
          next unless activity_data.is_a?(Hash) && activity_data[:activity_name].is_a?(Array)

          old_name, new_name = activity_data[:activity_name]
          next if old_name == new_name

          if old_name.nil? && new_name.present?
            add_message(humanized_changes, 'journey_activities.added_activity_name', { activity_name: new_name })
          elsif old_name.present? && new_name.present?
            add_bold_message(humanized_changes, 'journey_activities.modified_activity_name',
              old_name: old_name, new_name: new_name)
          end
        end
      end

      # Consolidated initiator processing
      def process_initiator_changes(humanized_changes, changes)
        initiator_changes = changes[:initiator] || changes['initiator']
        return if initiator_changes.blank?

        add_admin_message_if_needed(humanized_changes, initiator_changes)
        process_initiator_type_changes(humanized_changes, initiator_changes)
        process_individual_changes(humanized_changes, initiator_changes)
      end

      def add_admin_message_if_needed(humanized_changes, initiator_changes)
        keys = %i[agent_group_type requester_group_type agent_groups requester_groups agent_group_workspaces]
        has_group_changes = keys.any? { |key| initiator_changes[key] || initiator_changes[key.to_s] }

        return unless has_group_changes

        admin_name = get_admin_name
        journey_name = @properties[:name]
        humanized_changes << [I18n.t('journey_activities.added_initiators_for_journey',
                                   admin_name: admin_name, journey_name: journey_name)]
      end

      def process_initiator_type_changes(humanized_changes, initiator_changes)
        process_group_changes(humanized_changes, initiator_changes, :agent)
        process_group_changes(humanized_changes, initiator_changes, :requester)
      end

      def process_individual_changes(humanized_changes, initiator_changes)
        process_cancellation_and_stakeholder_changes(humanized_changes, initiator_changes)
      end

      def process_group_changes(humanized_changes, initiator_changes, group_type)
        config = get_group_config(group_type)
        group_type_field = initiator_changes[config[:type_field]] || initiator_changes[config[:type_field].to_s]

        if group_type_field.present? && group_type_field.is_a?(Array) && group_type_field.length == 2
          old_type, new_type = group_type_field

          return if handle_type_removal(humanized_changes, old_type, new_type, initiator_changes, config)
          return if handle_type_modification(humanized_changes, old_type, new_type, initiator_changes, config)

          if new_type.present?
            handle_initial_type_set(humanized_changes, new_type, initiator_changes, config)
            return
          end
        end

        process_individual_group_fields(humanized_changes, initiator_changes, config)
      end

      def get_group_config(group_type)
        if group_type == :agent
          {
            type_field: :agent_group_type,
            initiator_label: 'Agent initiators',
            known_types: [
              TransformerConstants::GROUP_TYPE_ALL_AGENTS,
              TransformerConstants::GROUP_TYPE_AGENT_GROUPS,
              TransformerConstants::GROUP_TYPE_AGENT_WORKSPACES,
              TransformerConstants::GROUP_TYPE_AGENTS_IN_WORKSPACE
            ],
            individual_fields: [
              { field: TransformerConstants::FIELD_AGENT_GROUPS, method: :process_agent_groups_change },
              { field: TransformerConstants::FIELD_AGENT_GROUP_WORKSPACES, method: :process_agent_group_workspaces_change }
            ],
            format_label_method: :format_agent_group_type_label,
            initial_set_method: :handle_agent_initial_type_set
          }
        else
          {
            type_field: :requester_group_type,
            initiator_label: 'Requester initiators',
            known_types: [
              TransformerConstants::GROUP_TYPE_ALL_REQUESTERS,
              TransformerConstants::GROUP_TYPE_REQUESTER_GROUPS
            ],
            individual_fields: [
              { field: TransformerConstants::FIELD_REQUESTER_GROUPS, method: :process_requester_groups_change }
            ],
            format_label_method: :format_requester_group_type_label,
            initial_set_method: :handle_requester_initial_type_set
          }
        end
      end

      def handle_type_removal(humanized_changes, old_type, new_type, initiator_changes, config)
        return false unless old_type.present? && new_type.nil?

        old_type_label = send(config[:format_label_method], old_type, initiator_changes, true)
        add_attribute_change_message(humanized_changes, config[:initiator_label], old_type_label, get_none_value)
        true
      end

      def handle_type_modification(humanized_changes, old_type, new_type, initiator_changes, config)
        return false unless old_type.present? && new_type.present? && old_type != new_type
        return false unless config[:known_types].include?(old_type) && config[:known_types].include?(new_type)

        old_type_label = send(config[:format_label_method], old_type, initiator_changes, true)
        new_type_label = send(config[:format_label_method], new_type, initiator_changes, false)
        add_attribute_change_message(humanized_changes, config[:initiator_label], old_type_label, new_type_label)
        true
      end

      def handle_initial_type_set(humanized_changes, new_type, initiator_changes, config)
        send(config[:initial_set_method], humanized_changes, new_type, initiator_changes)
      end

      def process_individual_group_fields(humanized_changes, initiator_changes, config)
        config[:individual_fields].each do |field_config|
          process_field_change(humanized_changes, initiator_changes, field_config[:field], field_config[:method])
        end
      end

      def process_agent_group_changes(humanized_changes, initiator_changes)
        process_group_changes(humanized_changes, initiator_changes, :agent)
      end

      def process_requester_group_changes(humanized_changes, initiator_changes)
        process_group_changes(humanized_changes, initiator_changes, :requester)
      end

      def process_cancellation_and_stakeholder_changes(humanized_changes, initiator_changes)
        process_field_change(humanized_changes, initiator_changes, TransformerConstants::FIELD_ALLOW_INITIATOR_CANCELLATION, :process_cancellation_permission_change)
        process_field_change(humanized_changes, initiator_changes, TransformerConstants::FIELD_STAKEHOLDER_ID, :process_stakeholder_id_change)
      end

      def process_field_change(humanized_changes, initiator_changes, field_name, method_name)
        field_value = get_field_value(initiator_changes, field_name)
        send(method_name, humanized_changes, field_value) if field_value.present?
      end

      def get_field_value(initiator_changes, field_name)
        initiator_changes[field_name.to_sym] || initiator_changes[field_name]
      end

      def handle_agent_initial_type_set(humanized_changes, new_type, initiator_changes)
        case new_type
        when TransformerConstants::GROUP_TYPE_ALL_AGENTS
          humanized_changes << [I18n.t('journey_activities.set_initiators_all_agents')]
        when TransformerConstants::GROUP_TYPE_AGENT_GROUPS
          group_names = extract_group_names_from_changes(initiator_changes[:agent_groups] || initiator_changes['agent_groups'])
          add_group_message(humanized_changes, 'journey_activities.set_initiators_agent_groups', group_names)
        when TransformerConstants::GROUP_TYPE_AGENT_WORKSPACES, TransformerConstants::GROUP_TYPE_AGENTS_IN_WORKSPACE
          workspace_names = extract_workspace_names_from_changes(initiator_changes[:agent_group_workspaces] || initiator_changes['agent_group_workspaces'])
          add_group_message(humanized_changes, 'journey_activities.set_initiators_agents_in_workspaces', workspace_names)
        end
      end

      def handle_requester_initial_type_set(humanized_changes, new_type, initiator_changes)
        case new_type
        when TransformerConstants::GROUP_TYPE_ALL_REQUESTERS
          humanized_changes << [I18n.t('journey_activities.set_initiators_all_requesters')]
        when TransformerConstants::GROUP_TYPE_REQUESTER_GROUPS
          group_names = extract_group_names_from_changes(initiator_changes[:requester_groups] || initiator_changes['requester_groups'])
          add_group_message(humanized_changes, 'journey_activities.set_initiators_requester_groups', group_names)
        end
      end

      def format_agent_group_type_label(type, initiator_changes, use_old_value)
        case type
        when TransformerConstants::GROUP_TYPE_ALL_AGENTS
          'All agents'
        when TransformerConstants::GROUP_TYPE_AGENT_GROUPS
          format_agent_groups_label(initiator_changes, use_old_value)
        when TransformerConstants::GROUP_TYPE_AGENT_WORKSPACES, TransformerConstants::GROUP_TYPE_AGENTS_IN_WORKSPACE
          format_agent_workspaces_label(initiator_changes, use_old_value)
        else
          type.to_s.humanize
        end
      end

      def format_agent_groups_label(initiator_changes, use_old_value)
        groups_key = use_old_value ? 0 : 1
        groups_array = (initiator_changes[:agent_groups] || initiator_changes['agent_groups'])
        return 'Agent groups' unless groups_array.is_a?(Array) && groups_array.length == 2

        group_names = extract_group_names_from_array(groups_array[groups_key] || [])
        group_names.any? ? "Agent groups (#{group_names.join(', ')})" : 'Agent groups'
      end

      def format_agent_workspaces_label(initiator_changes, use_old_value)
        workspaces_key = use_old_value ? 0 : 1
        workspaces_data = initiator_changes[:agent_group_workspaces] || initiator_changes['agent_group_workspaces']
        return 'Agents in workspaces' unless workspaces_data.is_a?(Hash)

        workspace_names = workspaces_data.values.filter_map do |workspace_data|
          next unless workspace_data.is_a?(Hash)
          name_array = workspace_data[:name] || workspace_data['name']
          name_array[workspaces_key] if name_array.is_a?(Array) && name_array.length > workspaces_key
        end.compact
        workspace_names.any? ? "Agents in workspaces (#{workspace_names.join(', ')})" : 'Agents in workspaces'
      end

      def format_requester_group_type_label(type, initiator_changes, use_old_value)
        case type
        when TransformerConstants::GROUP_TYPE_ALL_REQUESTERS
          'All requesters'
        when TransformerConstants::GROUP_TYPE_REQUESTER_GROUPS
          groups_key = use_old_value ? 0 : 1
          groups_array = (initiator_changes[:requester_groups] || initiator_changes['requester_groups'])
          if groups_array.is_a?(Array) && groups_array.length == 2
            group_names = extract_group_names_from_array(groups_array[groups_key] || [])
            group_names.any? ? "Requester groups (#{group_names.join(', ')})" : 'Requester groups'
          else
            'Requester groups'
          end
        else
          type.to_s.humanize
        end
      end

      def add_group_message(humanized_changes, translation_key, names)
        interpolation_vars = if translation_key.include?('workspaces')
          { workspace_names: names.join(', ') }
        else
          { group_names: names.join(', ') }
        end
        add_conditional_message(humanized_changes, names.any?, translation_key, interpolation_vars)
      end

      # Consolidated extraction methods
      def extract_group_names_from_changes(groups_changes)
        return [] if groups_changes.blank?
        return [] unless groups_changes.is_a?(Array) && groups_changes.length == 2

        new_groups_array = groups_changes[1]
        return [] unless new_groups_array.is_a?(Array)

        extract_group_names_from_array(new_groups_array)
      end

      def extract_workspace_names_from_changes(workspaces_changes)
        return [] unless workspaces_changes.is_a?(Hash)

        workspaces_changes.values.filter_map do |workspace_data|
          next unless workspace_data.is_a?(Hash)
          name_array = workspace_data[:name] || workspace_data['name']
          name_array[1] if name_array.is_a?(Array) && name_array.length >= 2
        end
      end

      # Consolidated field processing
      def process_additional_changes(humanized_changes)
        additional_changes = @entry.dig(:content, :additional_changes)&.with_indifferent_access
        additional_properties = @entry.dig(:content, :additional_properties)&.with_indifferent_access

        Rails.logger.debug "Journey: Processing additional changes - additional_changes present: #{additional_changes.present?}, additional_properties present: #{additional_properties.present?}"

        return unless additional_changes&.dig(:form, :fields) && additional_properties&.dig(:form, :fields)

        Rails.logger.debug "Journey: Processing form field changes"
        process_form_field_changes(humanized_changes, additional_changes[:form][:fields], additional_properties[:form][:fields])
      end

      def process_form_field_changes(humanized_changes, field_changes, field_properties)
        field_changes.each do |field_name, field_data|
          next unless field_data.is_a?(Hash)

          case determine_field_change_type(field_data)
          when :addition
            complete_field_data = find_complete_field_data(field_properties, field_name)
            next unless complete_field_data
            process_field_addition(humanized_changes, field_name, field_data, complete_field_data)
          when :deletion
            process_field_deletion(humanized_changes, field_name, field_data)
          when :modification
            process_field_modification(humanized_changes, field_name, field_data, field_properties)
          else
            # do nothing
          end

          nested_fields = field_data[:fields] || []
          next if nested_fields.blank?
          process_form_field_changes(humanized_changes, nested_fields, field_properties)
        end
      end

      def find_complete_field_data(fields, target_name)
        fields.each do |field|
          f = field.with_indifferent_access
          return field if f[:name].to_s == target_name

          found = find_complete_field_data(f[:fields] || [], target_name)
          return found if found
        end
        nil
      end

      def determine_field_change_type(field_data)
        top_level_values = field_data.reject { |_k, v| v.is_a?(Hash) }

        if top_level_values.values.all? { |v| v.is_a?(Array) && v[0].nil? }
          :addition
        elsif field_deletion?(field_data)
          :deletion
        elsif field_modification?(field_data)
          :modification
        else
          :skip
        end
      end

      def process_field_addition(humanized_changes, field_name, field_data, complete_field_data)
        return if position_only_change?(field_data)

        field_label = extract_field_label(field_data, field_name)
        humanized_changes << [I18n.t('journey_activities.added_field_to_initiator_form', field_name: field_label)]
        process_field_properties(humanized_changes, field_data, complete_field_data)
      end

      def process_field_deletion(humanized_changes, field_name, field_data)
        field_label = extract_field_label_from_deletion_data(field_data) || field_name
        humanized_changes << [I18n.t('journey_activities.removed_field_from_initiator_form', field_name: field_label)]
      end

      def process_field_modification(humanized_changes, field_name, field_data, field_properties)
        field_data = field_data.with_indifferent_access
        complete_field_data = find_complete_field_data(field_properties, field_name)
        return unless complete_field_data

        field_label = extract_field_label(field_data, field_name)
        humanized_changes << [I18n.t('journey_activities.updated_field', field_name: field_label)]

        field_data.each do |property, values|
          next unless values.is_a?(Array) && values.length == 2
          next if values[0] == values[1]

          process_field_property_change(humanized_changes, property, values[0], values[1], complete_field_data)
        end
        # Process field_options if present (can be hash or array format)
        field_options = field_data[:field_options] || field_data['field_options']
        return if field_options.blank?

        field_type = get_field_type_from_field_data(complete_field_data)
        if field_type == TransformerConstants::FIELD_TYPE_ATTACHMENT
          # For attachment fields, use process_attachment_field_options to handle help_text and maximum_number_of_files
          process_attachment_field_options(humanized_changes, field_options, field_data, complete_field_data)
        else
          process_common_field_options_update(humanized_changes, field_options)
        end
      end

      # Consolidated field property processing
      def process_field_properties(humanized_changes, field_data, complete_field_data)
        ignore_properties = %w[reference regex name field_options internal custom nodegroup_skip
                              column_type_blob column_name derived builder validatable encrypted
                              id account_id position type form_id editable created_at
                              updated_at parent parent_id]

        processed_properties = Set.new

        field_data.each do |property, value|
          next if value.nil? || ignore_properties.include?(property.to_s) || processed_properties.include?(property.to_s)

          actual_value = extract_value_from_change_array(value)
          next if actual_value.nil?

          process_single_property(humanized_changes, property, actual_value, complete_field_data, processed_properties)
        end

        process_choices_and_options(humanized_changes, complete_field_data, processed_properties, field_data)
      end

      def process_single_property(humanized_changes, property, actual_value, complete_field_data, processed_properties)
        case property.to_s
        when TransformerConstants::FIELD_PROPERTY_LABEL
          type = get_field_type_from_field_data(complete_field_data)
          if type == TransformerConstants::CUSTOM_RICH_TEXT
            property_set_message(humanized_changes, 'Content', html_escape(actual_value))
          else
            humanized_changes << [I18n.t('journey_activities.set_field_label', label: actual_value)]
          end
        when TransformerConstants::FIELD_PROPERTY_REQUIRED
          add_required_message(humanized_changes, actual_value)
        when TransformerConstants::FIELD_PROPERTY_DATA_SOURCE
          add_data_source_message(humanized_changes, actual_value)
        when TransformerConstants::FIELD_PROPERTY_PLACEHOLDER
          add_placeholder_message(humanized_changes, actual_value)
        when TransformerConstants::FIELD_PROPERTY_CHOICES
          process_choices_property(humanized_changes, actual_value, complete_field_data)
        when TransformerConstants::FIELD_PROPERTY_CONDITIONS
          add_condition_message(humanized_changes, actual_value)
        when TransformerConstants::FIELD_PROPERTY_FIELDS
          process_nested_fields(humanized_changes, actual_value)
        when TransformerConstants::FIELD_PROPERTY_DELETE
          add_property_change_common_message(humanized_changes, TransformerConstants::FIELD_PROPERTY_DELETE, actual_value)
        end

        processed_properties.add(property.to_s)
      end

      def add_required_message(humanized_changes, value)
        key = value ? 'journey_activities.set_mandatory_field_true' : 'journey_activities.set_mandatory_field_false'
        humanized_changes << [I18n.t(key)]
      end

      def add_data_source_message(humanized_changes, value)
        data_source_name = get_data_source_name(value.to_i)
        case data_source_name
        when TransformerConstants::DATA_SOURCE_ALL_USERS
          humanized_changes << [I18n.t('journey_activities.set_data_source_all_users')]
        when TransformerConstants::DATA_SOURCE_AGENTS
          humanized_changes << [I18n.t('journey_activities.set_data_source_agents')]
        else
          property_set_message(humanized_changes, 'data source', data_source_name)
        end
      end

      def add_placeholder_message(humanized_changes, value)
        return if value.blank?
        humanized_changes << [I18n.t('journey_activities.set_placeholder', value: value)]
      end

      def add_condition_message(humanized_changes, value)
        return if value.blank?
        condition_text = format_condition_text(value)
        humanized_changes << [I18n.t('journey_activities.set_condition', condition: condition_text)] if condition_text.present?
      end

      def process_choices_property(humanized_changes, actual_value, complete_field_data)
        choices_data = complete_field_data&.dig(:choices) || complete_field_data&.dig('choices')
        return if choices_data.blank?

        choices_text = extract_choices_text(choices_data)
        return if choices_text.blank?

        field_type = get_field_type_from_field_data(complete_field_data)
        add_choices_message(humanized_changes, field_type, choices_text)
      end

      # Fixed: Layout/EndAlignment
      def add_choices_message(humanized_changes, field_type, choices_text)
        translation_key = case field_type
        when TransformerConstants::FIELD_TYPE_DROPDOWN then 'journey_activities.set_dropdown_choices'
        when TransformerConstants::FIELD_TYPE_RADIO then 'journey_activities.set_radio_choices'
        when TransformerConstants::FIELD_TYPE_MULTISELECT then 'journey_activities.set_multiselect_choices'
        when TransformerConstants::FIELD_TYPE_DEPENDENT then 'journey_activities.set_dependent_choices'
        else 'journey_activities.set_dropdown_choices'
        end

        humanized_changes << [I18n.t(translation_key, choices: choices_text)]
      end

      def process_nested_fields(humanized_changes, actual_value)
        return unless actual_value.is_a?(Array)

        actual_value.each do |nested_field|
          next unless nested_field.is_a?(Hash)
          process_nested_field_addition(humanized_changes, nested_field)
        end
      end

      def process_nested_field_addition(humanized_changes, nested_field)
        field_name = nested_field[:name]
        return unless field_name

        humanized_field_name = humanize_field_name(field_name)
        humanized_changes << [I18n.t('journey_activities.added_field_to_initiator_form', field_name: humanized_field_name)]
        process_field_properties(humanized_changes, nested_field, nested_field)
      end

      # Consolidated utility methods
      def get_journey_type_name(type_id)
        return get_none_value if type_id.blank?

        journey_type_data = @associations&.dig(:journey_type) || @associations&.dig('journey_type')
        return get_none_value unless journey_type_data

        type_entry = journey_type_data[type_id.to_s] || journey_type_data[type_id.to_s.to_sym]
        return get_none_value unless type_entry.is_a?(Hash)

        type_entry[:name] || type_entry['name'] || get_none_value
      end

      def get_admin_name
        @entry.dig(:actor, :name) ||
        @associations&.dig(:updator, @entry.dig(:content, :properties, :updated_by).to_s, :name) ||
        "Admin"
      end

      def attribute_translation(key)
        translation_key = "journey_activities.attributes.#{key}"
        I18n.exists?(translation_key) ? I18n.t(translation_key) : key.to_s.humanize
      end

      def get_field_type_from_field_data(field_data)
        field_type_id = field_data[:type] || field_data['type']
        return TransformerConstants::FIELD_TYPE_DROPDOWN if field_type_id.blank?

        # Get the field type token from constants
        field_type_token = ServiceFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY[field_type_id]
        return TransformerConstants::FIELD_TYPE_DROPDOWN unless field_type_token

        case field_type_token.to_s
        when 'custom_radio'
          TransformerConstants::FIELD_TYPE_RADIO
        when 'custom_dropdown'
          TransformerConstants::FIELD_TYPE_DROPDOWN
        when 'custom_multi_select_dropdown'
          TransformerConstants::FIELD_TYPE_MULTISELECT
        when 'custom_dependent', 'nested_field'
          TransformerConstants::FIELD_TYPE_DEPENDENT
        when 'custom_attachment'
          TransformerConstants::FIELD_TYPE_ATTACHMENT
        when TransformerConstants::CUSTOM_RICH_TEXT
          TransformerConstants::CUSTOM_RICH_TEXT
        else
          TransformerConstants::FIELD_TYPE_DROPDOWN
        end
      end

      def extract_value_from_change_array(value)
        ((value.is_a?(Array) && value.length == 2) ? value[1] : value)
      end

      def extract_field_label(field_data, field_name)
        extract_field_label_from_data(field_data, field_name, use_old_value: false)
      end

      def extract_field_label_from_deletion_data(field_data)
        field_name = field_data[:name] || field_data['name']
        extract_field_label_from_data(field_data, field_name, use_old_value: true)
      end

      def extract_choices_text(choices_data)
        return '' if choices_data.blank?

        if choices_data.is_a?(Array)
          extract_choices_from_array(choices_data)
        elsif choices_data.is_a?(Hash)
          extract_choices_from_hash(choices_data)
        else
          ''
        end
      end

      def extract_choices_from_array(choices_data)
        choices_data.filter_map do |choice|
          next unless choice.is_a?(Hash)

          label = choice[:label] || choice['label']
          if label.present? && label.strip.length > 0
            label.strip
          else
            value = choice[:value] || choice['value']
            (value.present? && value.strip.length > 0) ? value.strip : nil
          end
        end.join(', ')
      end

      # Refactored: Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
      def extract_choices_from_hash(choices_data)
        return '' if choices_data.blank?

        choices_data.values.filter_map do |choice|
          next unless choice.is_a?(Hash)
          extract_single_choice_label_or_value(choice)
        end.compact.join(', ')
      end

      def extract_single_choice_label_or_value(choice)
        label = extract_choice_label(choice)
        return label.strip if label.present? && label.strip.length > 0

        value = extract_choice_value(choice)
        (value.present? && value.strip.length > 0) ? value.strip : nil
      end

      def extract_choice_label(choice)
        label_array = choice[:label] || choice['label']
        extract_array_value(label_array)
      end

      def extract_choice_value(choice)
        value_array = choice[:value] || choice['value']
        extract_array_value(value_array)
      end

      def extract_array_value(value)
        (value.is_a?(Array) && value.length == 2) ? value[1] : value
      end

      def process_field_options(humanized_changes, field_options, field_data, field_changes_data = nil)
        return unless field_changes_data

        field_options_changes = field_changes_data.dig(:field_options) || field_changes_data.dig('field_options')
        return if field_options_changes.blank?

        return unless field_options.is_a?(Hash)

        field_type = get_field_type_from_field_data(field_data)

        if field_type == TransformerConstants::FIELD_TYPE_ATTACHMENT
          process_attachment_field_options(humanized_changes, field_options, field_changes_data, field_data)
        else
          process_common_field_options(humanized_changes, field_options, field_changes_data)
        end
      end

      def process_attachment_field_options(humanized_changes, field_options, field_changes_data = nil, complete_field_data = nil)
        field_options_changes = extract_field_options_changes(field_changes_data)
        allowed_options = %w[formserv_maximum_number_of_files help_text formserv_accepted_file_types]

        field_options_changes.each do |field_options_change_key, field_options_change_value|
          next unless valid_field_option_change?(field_options_change_value)

          option_key = field_options_change_key.to_s
          next unless allowed_options.include?(option_key)

          process_single_attachment_field_option(humanized_changes, option_key, field_options_change_value, field_changes_data, complete_field_data)
        end
      end

      def extract_field_options_changes(field_changes_data)
        field_changes_data&.dig(:field_options) || field_changes_data&.dig('field_options') || {}
      end

      def valid_field_option_change?(field_options_change_value)
        field_options_change_value.is_a?(Array) && field_options_change_value.length == 2
      end

      def process_single_attachment_field_option(humanized_changes, option_key, field_options_change_value, field_changes_data, complete_field_data)
        case option_key
        when 'formserv_accepted_file_types'
          process_supported_file_types_change(humanized_changes, field_options_change_value)
        when 'help_text'
          # For help_text, get the value from hint property instead
          process_help_text_from_hint(humanized_changes, field_options_change_value, field_changes_data, complete_field_data)
        when 'formserv_maximum_number_of_files'
          # For formserv_maximum_number_of_files, get the value from maximum_number_of_files property instead
          process_maximum_files_from_property(humanized_changes, field_options_change_value, field_changes_data, complete_field_data)
        else
          process_field_option_change(humanized_changes, option_key, field_options_change_value)
        end
      end

      def process_help_text_from_hint(humanized_changes, help_text_change, field_changes_data, complete_field_data = nil)
        hint_old_val, hint_new_val = extract_hint_values(field_changes_data, complete_field_data)
        old_val, new_val = help_text_change
        actual_old_val = hint_old_val.presence || old_val
        actual_new_val = hint_new_val.presence || new_val

        add_help_text_message(humanized_changes, actual_old_val, actual_new_val)
      end

      def extract_hint_values(field_changes_data, complete_field_data)
        hint_old_val = nil
        hint_new_val = nil

        # Check field_changes_data first (update events)
        hint_change = field_changes_data&.dig(:hint) || field_changes_data&.dig('hint')
        if hint_change.is_a?(Array) && hint_change.length == 2
          hint_old_val = hint_change[0]
          hint_new_val = hint_change[1]
        end

        # If not found in changes, check complete_field_data (create events)
        if hint_new_val.blank? && complete_field_data
          hint_value = complete_field_data[:hint] || complete_field_data['hint']
          hint_new_val = hint_value if hint_value.present?
        end

        [hint_old_val, hint_new_val]
      end

      def add_help_text_message(humanized_changes, old_val, new_val)
        if old_val.blank? && new_val.present?
          add_message(humanized_changes, 'journey_activities.set_help_text', { help_text: new_val })
        elsif old_val.present? && new_val.blank?
          add_attribute_change_message(humanized_changes, I18n.t('journey_activities.help_text_label'), old_val, get_none_value)
        elsif old_val.present? && new_val.present? && old_val != new_val
          add_bold_message(humanized_changes, 'journey_activities.modified_help_text', { old_value: old_val, new_value: new_val })
        end
      end

      def process_maximum_files_from_property(humanized_changes, maximum_files_change, field_changes_data, complete_field_data = nil)
        # Get maximum_number_of_files value from field property (same pattern as help_text/hint)
        max_files_old_val, max_files_new_val = extract_maximum_files_values(field_changes_data, complete_field_data)
        old_val, new_val = maximum_files_change
        actual_old_val = max_files_old_val.presence || old_val
        actual_new_val = max_files_new_val.presence || new_val

        add_maximum_files_message(humanized_changes, actual_old_val, actual_new_val)
      end

      def extract_maximum_files_values(field_changes_data, complete_field_data)
        max_files_old_val, max_files_new_val = extract_from_changes_data(field_changes_data)
        max_files_new_val = extract_from_complete_data(complete_field_data) if max_files_new_val.blank?

        [max_files_old_val, max_files_new_val]
      end

      def extract_from_changes_data(field_changes_data)
        max_files_change = find_maximum_files_change(field_changes_data)
        return [nil, nil] unless max_files_change.is_a?(Array) && max_files_change.length == 2

        [max_files_change[0], max_files_change[1]]
      end

      def find_maximum_files_change(field_changes_data)
        return nil unless field_changes_data

        field_changes_data[:maximum_number_of_files] || field_changes_data['maximum_number_of_files'] ||
          field_changes_data[:formserv_maximum_number_of_files] || field_changes_data['formserv_maximum_number_of_files']
      end

      def extract_from_complete_data(complete_field_data)
        return nil unless complete_field_data

        max_files_value = find_maximum_files_value(complete_field_data)
        max_files_value.presence
      end

      def find_maximum_files_value(complete_field_data)
        complete_field_data[:maximum_number_of_files] || complete_field_data['maximum_number_of_files'] ||
          complete_field_data[:formserv_maximum_number_of_files] || complete_field_data['formserv_maximum_number_of_files']
      end

      def add_maximum_files_message(humanized_changes, old_val, new_val)
        if old_val.blank? && new_val.present?
          add_message(humanized_changes, 'journey_activities.set_maximum_number_of_files', { count: new_val })
        elsif old_val.present? && new_val.blank?
          add_attribute_change_message(humanized_changes, I18n.t('journey_activities.maximum_number_of_files_label'), old_val, get_none_value)
        elsif old_val.present? && new_val.present? && old_val != new_val
          add_bold_message(humanized_changes, 'journey_activities.modified_maximum_number_of_files', { old_value: old_val, new_value: new_val })
        end
      end

      def process_field_option_change(humanized_changes, option_key, change)
        old_val, new_val = change
        field_name = humanize_field_option_name(option_key)
        add_attribute_change_message(humanized_changes, field_name, old_val, new_val)
      end

      def process_supported_file_types_change(humanized_changes, change)
        old_val, new_val = change
        old_file_types_text = old_val ? parse_file_types(old_val) : nil
        new_file_types_text = parse_file_types(new_val)
        return if new_file_types_text.blank?

        if old_val.nil?
          humanized_changes << [I18n.t('journey_activities.set_supported_file_types', file_types: new_file_types_text)]
        else
          humanized_changes << [I18n.t('journey_activities.modified_supported_file_types', old_file_types: old_file_types_text, new_file_types: new_file_types_text)]
        end
      end

      def parse_file_types(file_types)
        if file_types.is_a?(String)
          begin
            JSON.parse(file_types).join(', ')
          rescue JSON::ParserError
            file_types
          end
        elsif file_types.is_a?(Array)
          file_types.join(', ')
        else
          file_types.to_s
        end
      end

      def process_common_field_options(humanized_changes, field_options, field_changes_data = nil)
        return if field_changes_data.blank?

        field_options_changes = field_changes_data.dig(:field_options) || field_changes_data.dig('field_options')
        return if field_options_changes.blank?

        normalized_changes = field_options_changes.with_indifferent_access
        process_conditions_from_field_options(humanized_changes, normalized_changes)
        process_field_options_keys(humanized_changes, normalized_changes)
      end

      def process_field_options_keys(humanized_changes, normalized_changes)
        TransformerConstants::FIELD_OPTIONS_KEYS.each do |key|
          value = normalized_changes[key]
          next unless value.is_a?(Array) && value.length == 2
          next if key == TransformerConstants::FIELD_PROPERTY_CONDITIONS

          process_single_field_option(humanized_changes, key, value)
        end
      end

      def process_single_field_option(humanized_changes, key, value)
        if key == TransformerConstants::FIELD_PROPERTY_CONTENT_NAME
          humanized_changes << [I18n.t('journey_activities.set_field_label', label: value[1])]
        elsif key == TransformerConstants::FIELD_PROPERTY_DATA_SOURCE
          add_data_source_message(humanized_changes, value[1])
        else
          process_field_option_change(humanized_changes, key, value)
        end
      end

      def process_conditions_by_type(humanized_changes, conditions_array, translation_key)
        process_field_options_conditions_by_type(humanized_changes, conditions_array, translation_key)
      end

      def add_property_change_common_message(humanized_changes, field_name, value)
        add_bold_message(humanized_changes, 'audit_log.jolt_common.description.set_attribute_as', attribute_name: field_name, attribute_val: value)
      end

      def process_choices_and_options(humanized_changes, complete_field_data, processed_properties, field_data = nil)
        return unless complete_field_data

        process_choices_from_complete_data(humanized_changes, complete_field_data, processed_properties)
        process_field_options_from_complete_data(humanized_changes, complete_field_data, processed_properties, field_data)
      end

      def process_choices_from_complete_data(humanized_changes, complete_field_data, processed_properties)
        return if processed_properties.include?('choices')

        choices_data = complete_field_data[:choices] || complete_field_data['choices']
        return if choices_data.blank?

        choices_text = extract_choices_text(choices_data)
        return if choices_text.blank?

        field_type = get_field_type_from_field_data(complete_field_data)
        add_choices_message(humanized_changes, field_type, choices_text)
      end

      def process_field_options_from_complete_data(humanized_changes, complete_field_data, processed_properties, field_data = nil)
        return if processed_properties.include?('field_options')

        field_options = complete_field_data[:field_options] || complete_field_data['field_options']
        return if field_options.blank?

        process_field_options(humanized_changes, field_options, complete_field_data, field_data)
      end

      # Refactored: Metrics/CyclomaticComplexity (extracted logic to helper methods)
      def process_field_property_change(humanized_changes, property, old_value, new_value, field_data)
        property_key = property.to_s
        return add_label_change_message(humanized_changes, old_value, new_value, field_data) if property_key == TransformerConstants::FIELD_PROPERTY_LABEL
        return process_required_property_change(humanized_changes, old_value, new_value) if property_key == TransformerConstants::FIELD_PROPERTY_REQUIRED
        return add_data_source_change_message(humanized_changes, old_value, new_value) if property_key == TransformerConstants::FIELD_PROPERTY_DATA_SOURCE
        return process_placeholder_property_change(humanized_changes, old_value, new_value) if property_key == TransformerConstants::FIELD_PROPERTY_PLACEHOLDER
        return process_choices_modification(humanized_changes, old_value, new_value, field_data) if property_key == TransformerConstants::FIELD_PROPERTY_CHOICES
        return add_condition_change_message(humanized_changes, old_value, new_value) if property_key == TransformerConstants::FIELD_PROPERTY_CONDITIONS

        add_generic_property_change(humanized_changes, property, old_value, new_value)
      end

      def process_required_property_change(humanized_changes, old_value, new_value)
        humanized_changes << [I18n.t('journey_activities.modified_mandatory_field',
                                     old_value: old_value ? 'True' : 'False',
                                     new_value: new_value ? 'True' : 'False')]
      end

      def process_placeholder_property_change(humanized_changes, old_value, new_value)
        humanized_changes << [I18n.t('journey_activities.modified_placeholder',
                                     old_value: old_value || get_none_value,
                                     new_value: new_value || get_none_value)]
      end

      def add_label_change_message(humanized_changes, old_value, new_value, field_data)
        type = get_field_type_from_field_data(field_data)
        if type == TransformerConstants::CUSTOM_RICH_TEXT
          add_generic_property_change(humanized_changes, 'Content', html_escape(old_value), html_escape(new_value))
        else
          add_label_change_message_all(humanized_changes, old_value, new_value, field_data)
        end
      end

      def add_label_change_message_all(humanized_changes, old_value, new_value, field_data)
        if field_data[:fields] && field_data[:fields].any?
          humanized_changes << [I18n.t('journey_activities.modified_field_label_level2',
                                       old_label: old_value || get_none_value,
                                       new_label: new_value || get_none_value)]
        else
          humanized_changes << [I18n.t('journey_activities.modified_field_label',
                                       old_name: old_value || get_none_value,
                                       new_name: new_value || get_none_value)]
        end
      end

      def add_condition_change_message(humanized_changes, old_value, new_value)
        old_condition = format_condition_text(old_value) || get_none_value
        new_condition = format_condition_text(new_value) || get_none_value
        humanized_changes << [I18n.t('journey_activities.modified_condition',
        old_condition: old_condition, new_condition: new_condition)]
      end

      def add_generic_property_change(humanized_changes, property, old_value, new_value)
        property_name = property.to_s.humanize.downcase
        humanized_changes << [I18n.t('journey_activities.modified_property_value',
          property_name: property_name,
          old_value: old_value || get_none_value,
          new_value: new_value || get_none_value)]
      end

      # Fixed: Layout/EndAlignment
      def process_choices_modification(humanized_changes, old_choices, new_choices, field_data)
        return unless old_choices.is_a?(Array) && new_choices.is_a?(Array)

        old_choices_text = format_choices_for_display(old_choices)
        new_choices_text = format_choices_for_display(new_choices)
        field_type = get_field_type_from_field_data(field_data)

        translation_key = case field_type
        when TransformerConstants::FIELD_TYPE_DROPDOWN then 'journey_activities.modified_dropdown_choices'
        when TransformerConstants::FIELD_TYPE_RADIO then 'journey_activities.modified_radio_choices'
        when TransformerConstants::FIELD_TYPE_MULTISELECT then 'journey_activities.modified_multiselect_choices'
        when TransformerConstants::FIELD_TYPE_DEPENDENT then 'journey_activities.modified_dependent_choices'
        else 'journey_activities.modified_dropdown_choices'
        end

        humanized_changes << [I18n.t(translation_key,
          old_choices: old_choices_text, new_choices: new_choices_text)]
      end

      def format_choices_for_display(choices)
        return get_none_value if choices.blank?

        choices.map do |choice|
          if choice.is_a?(Hash)
            choice[:label] || choice[:value] || choice.to_s
          else
            choice.to_s
          end
        end.join(', ')
      end

      def format_condition_text(condition)
        # Use shared method for field_options conditions
        format_field_options_condition_text(condition)
      end

      def resolve_condition_value(condition)
        # Use shared method for field_options conditions
        resolve_field_options_condition_value(condition)
      end

      # Override field_modification? to include contains_modification check (Journey-specific logic)
      def field_modification?(field_data)
        has_modification_arrays = contains_modification?(field_data)
        has_field_options_change = contains_modification?(field_data[:field_options]) || field_options_conditions?(field_data[:field_options])

        has_modification_arrays || has_field_options_change
      end

      def contains_modification?(data)
        data&.values&.any? do |v|
          v.is_a?(Array) && v.length == 2 && v.none?(&:nil?)
        end || false
      end

      def nested_changes_in_field_data?(field_data)
        field_data.values.any? do |v|
          v.is_a?(Hash) && v.values.any? do |nested_v|
            nested_v.is_a?(Hash) && nested_v.values.any? do |nested_array|
              nested_array.is_a?(Array) && nested_array.length == 2 && !nested_array[0].nil? && !nested_array[1].nil?
            end
          end
        end
      end

      def position_only_change?(field_data)
        return false unless field_data.is_a?(Hash)

        return true if field_data.keys.length == 1 && field_data.key?('position')

        non_position_keys = field_data.keys.reject do |key|
          POSITION_KEYS.include?(key.to_s) || METADATA_KEYS.include?(key.to_s)
        end

        meaningful_changes_in_keys?(field_data, non_position_keys).empty?
      end

      def meaningful_changes_in_keys?(field_data, keys)
        keys.select do |key|
          value = field_data[key]
          if value.is_a?(Array) && value.length == 2
            value[0] != value[1] && value[1] != nil
          else
            value.present?
          end
        end
      end

      def process_cancellation_permission_change(humanized_changes, cancellation_data)
        return unless cancellation_data.is_a?(Array) && cancellation_data.length == 2

        old_value, new_value = cancellation_data
        return if old_value == new_value

        if new_value == true
          humanized_changes << [I18n.t('journey_activities.enabled_allow_initiators_cancel')]
        elsif new_value == false
          humanized_changes << [I18n.t('journey_activities.disabled_allow_initiators_cancel')]
        end
      end

      def process_stakeholder_id_change(humanized_changes, stakeholder_data)
        return unless stakeholder_data.is_a?(Array) && stakeholder_data.length == 2

        old_id, new_id = stakeholder_data

        case [old_id.present?, new_id.present?]
        when [false, true] # New stakeholder assigned
          humanized_changes << [I18n.t('journey_activities.set_stakeholder', stakeholder_title: new_id)]
        when [true, true] # Stakeholder changed
          if old_id != new_id
            humanized_changes << [I18n.t('journey_activities.modified_stakeholder',
              old_stakeholder: old_id, new_stakeholder: new_id)]
          end
        when [true, false] # Stakeholder removed
          humanized_changes << [I18n.t('journey_activities.deleted_stakeholder', stakeholder_name: old_id)]
        end
      end

      def get_agent_group_name(group_id)
        return get_none_value if group_id.blank?

        agent_groups = @associations[:agent_groups] || @associations['agent_groups']
        return get_none_value if agent_groups.blank?

        # Try different key formats to match the associations structure
        group_data = find_association_data(agent_groups, group_id)
        return get_none_value if group_data.blank?

        result = group_data[:name] || group_data['name'] || get_none_value
        result
      end

      def get_workspace_name(workspace_id)
        return get_none_value if workspace_id.blank?

        workspaces = @associations[:workspace] || @associations['workspace']
        return get_none_value if workspaces.blank?

        # Try different key formats to match the associations structure
        workspace_data = find_association_data(workspaces, workspace_id)
        return get_none_value if workspace_data.blank?

        result = workspace_data[:name] || workspace_data['name'] || get_none_value
        result
      end

      def find_association_data(associations, id)
        associations[id.to_s] || associations[id.to_s.to_sym] || associations[id]
      end

      def extract_phase_id(phase_key, phase_data)
        phase_key.to_s.sub(/^phase_/, '').to_i
      end

      def get_activity_name(activity_id)
        return get_none_value if activity_id.blank?

        phases_data = get_phases_data_from_properties
        return "Activity #{activity_id}" if phases_data.blank?

        phases = get_phases_from_data(phases_data)
        return "Activity #{activity_id}" if phases.blank?

        activity_name = find_activity_name_in_phases(phases, activity_id)
        activity_name || "Activity #{activity_id}"
      end

      def get_phases_data_from_properties
        @properties[:phases_activity] || @properties['phases_activity']
      end

      def get_phases_from_data(phases_data)
        phases_data[:phases] || phases_data['phases']
      end

      def find_activity_name_in_phases(phases, activity_id)
        phases.each do |phase|
          activities = get_activities_from_phase(phase)
          next if activities.blank?

          activity = find_activity_by_id(activities, activity_id)
          next unless activity

          activity_name = get_activity_name_from_activity(activity)
          return activity_name if activity_name.present?
        end
        nil
      end

      def get_activities_from_phase(phase)
        phase[:activities] || phase['activities']
      end

      def find_activity_by_id(activities, activity_id)
        activities.find { |a| get_activity_id_from_activity(a).to_s == activity_id.to_s }
      end

      def get_activity_id_from_activity(activity)
        activity[:activity_id] || activity['activity_id']
      end

      def get_activity_name_from_activity(activity)
        activity[:name] || activity['name']
      end

      def get_phase_name(phase_id, phase_data = nil)
        # resolve from properties[:phases_activity][:phases]
        phases_data = @properties[:phases_activity] || @properties['phases_activity']
        return "Phase #{phase_id}" if phases_data.blank?

        phases = phases_data[:phases] || phases_data['phases']
        return "Phase #{phase_id}" if phases.blank?

        # Find phase by phase_id
        phase = phases.find { |p| (p[:phase_id] || p['phase_id']).to_s == phase_id.to_s }
        return "Phase #{phase_id}" unless phase

        phase_name = phase[:phase_name] || phase['phase_name']
        return phase_name if phase_name.present?

        "Phase #{phase_id}"
      end

      def process_boolean_permission_change(humanized_changes, change_array, enabled_key, disabled_key, context_vars = {})
        return unless change_array.is_a?(Array) && change_array.length == 2

        old_val, new_val = change_array
        return if old_val == new_val

        translation_key = new_val ? enabled_key : disabled_key
        add_bold_message(humanized_changes, translation_key, context_vars)
      end

      # Additional methods for group processing
      def process_agent_groups_change(humanized_changes, agent_groups_changes)
        process_groups_change(
          humanized_changes,
          agent_groups_changes,
          'journey_activities.set_initiators_agent_groups',
          'Agent groups'
        )
      end

      def process_agent_group_workspaces_change(humanized_changes, workspaces_changes)
        return unless workspaces_changes.is_a?(Hash)

        old_workspace_names, new_workspace_names = extract_workspace_names_from_workspaces_data(workspaces_changes)
        process_workspace_changes(humanized_changes, old_workspace_names, new_workspace_names)
      end

      def extract_workspace_names_from_workspaces_data(workspaces_changes)
        old_workspace_names = []
        new_workspace_names = []

        workspaces_changes.values.each do |workspace_data|
          next unless workspace_data.is_a?(Hash)
          name_array = workspace_data[:name] || workspace_data['name']
          next unless name_array.is_a?(Array) && name_array.length == 2

          old_name = name_array[0]
          new_name = name_array[1]

          old_workspace_names << old_name if old_name.present?
          new_workspace_names << new_name if new_name.present?
        end

        [old_workspace_names, new_workspace_names]
      end

      def process_workspace_changes(humanized_changes, old_workspace_names, new_workspace_names)
        if old_workspace_names.empty? && new_workspace_names.any?
          add_group_message(humanized_changes, 'journey_activities.set_initiators_agents_in_workspaces', new_workspace_names)
        elsif old_workspace_names.any? && new_workspace_names.empty?
          add_attribute_change_message(humanized_changes, 'Agent group workspaces', old_workspace_names.join(', '), get_none_value)
        elsif old_workspace_names.any? && new_workspace_names.any? && old_workspace_names != new_workspace_names
          add_attribute_change_message(humanized_changes, 'Agent group workspaces', old_workspace_names.join(', '), new_workspace_names.join(', '))
        end
      end

      # Refactored: Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
      def process_requester_groups_change(humanized_changes, requester_groups_changes)
        process_groups_change(
          humanized_changes,
          requester_groups_changes,
          'journey_activities.set_initiators_requester_groups',
          'Requester groups'
        )
      end

      def process_groups_change(humanized_changes, groups_changes, translation_key, attribute_name)
        return if groups_changes.blank?

        return unless groups_changes.is_a?(Array) && groups_changes.length == 2
        old_groups_array, new_groups_array = groups_changes
        process_array_format_groups_change(humanized_changes, old_groups_array, new_groups_array, translation_key, attribute_name)
      end

      def process_array_format_groups_change(humanized_changes, old_groups_array, new_groups_array, translation_key, attribute_name)
        # Extract group names from arrays
        old_group_names = extract_group_names_from_array(old_groups_array)
        new_group_names = extract_group_names_from_array(new_groups_array)

        # Handle all three cases: addition, modification, removal
        if old_group_names.empty? && new_group_names.any?
          # Addition: Set groups
          add_group_message(humanized_changes, translation_key, new_group_names)
        elsif old_group_names.any? && new_group_names.empty?
          # Removal: Modified from groups to None
          add_attribute_change_message(humanized_changes, attribute_name, old_group_names.join(', '), get_none_value)
        elsif old_group_names.any? && new_group_names.any? && old_group_names != new_group_names
          # Modification: Modified from old groups to new groups
          add_attribute_change_message(humanized_changes, attribute_name, old_group_names.join(', '), new_group_names.join(', '))
        end
      end

      def extract_group_names_from_array(groups_array)
        return [] unless groups_array.is_a?(Array)

        groups_array.filter_map do |group|
          if group.is_a?(Hash)
            group[:group_name] || group['group_name']
          else
            nil
          end
        end
      end
    end # Closes class Journey
  end # Closes module Transformers
end
