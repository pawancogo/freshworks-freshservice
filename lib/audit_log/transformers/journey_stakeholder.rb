# frozen_string_literal: true
require_relative 'audit_log_helpers'

module AuditLog
  module Transformers
    class JourneyStakeholder < AuditLog::Transformers::ModuleTransformer
      include AuditLogHelpers

      IGNORE_KEYS = Set.new(COMMON_IGNORE_KEYS + [TransformerConstants::TEMP_STAKEHOLDER_ID]).freeze

      def process_transformer_specific_create(humanized_changes)
        # Stakeholder source
        if @properties[:source].present?
          source_description = format_stakeholder_source(@properties[:source])

          # For USER_FIELD source, append stakeholder title if available
          if @properties[:source] == TransformerConstants::STAKEHOLDER_SOURCE_USER_FIELD
            stakeholder_id = @properties.dig(:stakeholder_config, :stakeholder_id)
            if stakeholder_id.present?
              stakeholder_title = get_stakeholder_title(stakeholder_id)
              source_description = "#{source_description} > #{stakeholder_title}" if stakeholder_title.present?
            end
          end

          humanized_changes << [I18n.t('journey_activities.set_stakeholder_source', stakeholder_source: source_description)]
        end

        # Handle stakeholder configuration from changes if available
        changes = @entry.dig(:content, :changes)
        if changes.present?
          add_stakeholder_config_from_changes(humanized_changes, changes)
        else
          add_stakeholder_config_description(humanized_changes)
        end
      end

      def process_transformer_specific_update(humanized_changes, changes)
        # Process changes based on format
        process_changes(humanized_changes, changes)
      end

      def object_name(properties)
        properties[:title]
      end

      def object_linkable?
        true # Stakeholders can be linked to journey's board/activities page
      end

      def transform
        Rails.logger.info "JourneyStakeholder#transform: Starting transformation for action=#{@action}, object_id=#{@properties[:id]}"
        transformed_data = super
        Rails.logger.info "JourneyStakeholder#transform: After super, transformed_data blank?=#{transformed_data.blank?}, changes count=#{transformed_data&.dig(:changes)&.length || 0}"
        return if transformed_data.blank?
        # Get journey id from associations for frontend URL generation
        # Fallback to properties[:journey_id] if association lookup fails
        journey_id = get_journey_id_from_associations || @properties[:journey_id]
        transformed_data[:journey_id] = journey_id if journey_id
        Rails.logger.info "JourneyStakeholder#transform: Final output - journey_id=#{journey_id}, changes=#{transformed_data[:changes].inspect}"
        transformed_data
      end

      private

      def ignore_keys
        IGNORE_KEYS
      end

      def should_process?(attribute, state_change)
        attribute = attribute.to_s.downcase
        return false if ignore_keys.include?(attribute)

        # Handle hash format state changes (like stakeholder_config with nested structure)
        return true if state_change.is_a?(Hash)

        # For array format, use the base class logic
        super(attribute, state_change)
      end

      def should_process_direct_change?(attribute)
        attribute = attribute.to_s.downcase
        return false if IGNORE_KEYS.include?(attribute)
        return false if attribute.end_with?('_id') && attribute != TransformerConstants::JOURNEY_ID && attribute != TransformerConstants::FIELD_STAKEHOLDER_ID
        return false if attribute == TransformerConstants::CUSTOM_FIELDS
        return false if attribute == TransformerConstants::UPDATED_BY # Skip updated_by changes as they're not meaningful to users
        true
      end

      def process_attribute_change(humanized_changes, attribute, previous_val, new_val)
        log_debug("Processing attribute '#{attribute}'")

        case attribute.to_s
        when TransformerConstants::FIELD_TITLE
          return if previous_val == new_val
          add_message(humanized_changes, 'journey_activities.modified_stakeholder_title',
            old_title: previous_val, new_title: new_val)
        when TransformerConstants::FIELD_SOURCE
          process_source_change(humanized_changes, previous_val, new_val)
        when TransformerConstants::FIELD_STAKEHOLDER_ID
          process_stakeholder_id_change(humanized_changes, previous_val, new_val)
        when TransformerConstants::FIELD_STAKEHOLDER_CONFIG
          process_stakeholder_config_change(humanized_changes, previous_val, new_val)
        end
      end

      def process_source_change(humanized_changes, previous_val, new_val)
        old_source = format_stakeholder_source(previous_val)
        new_source = format_stakeholder_source(new_val)

        return if old_source == new_source

        add_message(humanized_changes, 'journey_activities.modified_stakeholder_source',
          old_source: old_source, new_source: new_source)

        process_source_change_fields(humanized_changes, previous_val, new_val)
      end

      # Removed duplicate earlier definition of process_stakeholder_id_change.

      # Helper methods for better organization
      def add_stakeholder_config_from_changes(humanized_changes, changes)
        stakeholder_config_changes = extract_stakeholder_config_from_changes(changes)
        return if stakeholder_config_changes.blank?

        process_stakeholder_config_by_format(humanized_changes, stakeholder_config_changes)
      end

      def extract_stakeholder_config_from_changes(changes)
        stakeholder_config_changes = changes.dig(TransformerConstants::FIELD_MODEL_CHANGES, TransformerConstants::FIELD_STAKEHOLDER_CONFIG, TransformerConstants::FIELD_STAKEHOLDER_CONFIG) || changes.dig(:stakeholder_config)
        stakeholder_config_changes = changes.dig(TransformerConstants::FIELD_STAKEHOLDER_CONFIG, TransformerConstants::FIELD_STAKEHOLDER_CONFIG) if stakeholder_config_changes.blank?
        stakeholder_config_changes = changes[TransformerConstants::FIELD_STAKEHOLDER_CONFIG] if stakeholder_config_changes.blank?
        # Handle the case where stakeholder_config is directly in changes with array values
        # Try both symbol and string keys
        if stakeholder_config_changes.blank?
          stakeholder_config_changes = changes.dig(:stakeholder_config) ||
                                     changes.dig('stakeholder_config') ||
                                     changes.dig(TransformerConstants::FIELD_STAKEHOLDER_CONFIG) ||
                                     changes['stakeholder_config']
        end
        stakeholder_config_changes
      end

      def process_stakeholder_config_by_format(humanized_changes, config_changes)
        case config_changes
        when Array
          process_array_stakeholder_config(humanized_changes, config_changes)
        when Hash
          has_array_values = config_changes.values.any? { |v| v.is_a?(Array) }
          if has_array_values
            process_hash_with_array_values(humanized_changes, config_changes)
          elsif config_changes.key?(:source) || config_changes.key?('source') || config_changes.key?(TransformerConstants::FIELD_SOURCE)
            process_hash_with_source_array(humanized_changes, config_changes)
          else
            process_single_stakeholder_config(humanized_changes, config_changes)
          end
        end
      end

      def process_array_stakeholder_config(humanized_changes, config_array)
        config_array.each do |item|
          add_field_message_for_stakeholder(humanized_changes, item)
        end
      end

      def process_hash_with_array_values(humanized_changes, config_hash)
        source = get_value_from_hash_or_array(config_hash, :source)
        field_label = get_value_from_hash_or_array(config_hash, :field_label)
        field_name = get_value_from_hash_or_array(config_hash, :field_name)
        form_name = get_value_from_hash_or_array(config_hash, :form_name)

        add_field_message_by_source(humanized_changes, source, field_label, field_name, config_hash, form_name)
      end

      def process_hash_with_source_array(humanized_changes, config_hash)
        source = get_value_from_hash_or_array(config_hash, :source)
        form_name = get_value_from_hash_or_array(config_hash, :form_name)
        field_name = get_value_from_hash_or_array(config_hash, :field_name)
        field_label = get_value_from_hash_or_array(config_hash, :field_label)

        field_label = get_field_label_from_properties if field_label.blank?

        add_field_message_by_source(humanized_changes, source, field_label, field_name, config_hash, form_name)
      end

      def process_single_stakeholder_config(humanized_changes, config_hash)
        source = config_hash[:source] || config_hash[TransformerConstants::FIELD_SOURCE]
        form_name = config_hash[:form_name] || config_hash[TransformerConstants::FIELD_FORM_NAME]
        field_name = config_hash[:field_name] || config_hash[TransformerConstants::FIELD_FIELD_NAME]
        field_label = config_hash[:field_label] || config_hash[TransformerConstants::FIELD_FIELD_LABEL]

        field_label = get_field_label_from_properties if field_label.blank?

        add_field_message_by_source(humanized_changes, source, field_label, field_name, config_hash, form_name)
      end

      def get_value_from_hash_or_array(hash, key)
        symbol_key = key
        string_key = key.to_s
        # Try symbol key first, then string key, handling both array and direct values
        value = hash[symbol_key]&.last || hash[string_key]&.last || hash[symbol_key] || hash[string_key]
        value
      end

      def get_field_label_from_properties
        return nil unless @properties[:stakeholder_config].is_a?(Hash)
        @properties[:stakeholder_config][:field_label] || @properties[:stakeholder_config][TransformerConstants::FIELD_FIELD_LABEL]
      end

      def add_field_message_for_stakeholder(humanized_changes, item)
        case item[:source]
        when TransformerConstants::STAKEHOLDER_SOURCE_INITIATOR_FORM
          add_initiator_form_message(humanized_changes, item[:field_label] || item[:field_name], item[:form_name])
        when TransformerConstants::STAKEHOLDER_SOURCE_USER_FIELD
          add_user_field_message(humanized_changes, item[:field_label] || item[:fs_user_field_id])
        end
      end

      def add_field_message_by_source(humanized_changes, source, field_label, field_name, config_hash, form_name = nil)
        # Normalize source to handle both "ACTIVITY_FORM" and "INITIATOR_FORM"
        normalized_source = normalize_stakeholder_source(source)

        case normalized_source
        when TransformerConstants::STAKEHOLDER_SOURCE_INITIATOR_FORM
          add_initiator_form_message(humanized_changes, field_label, form_name, field_name)
        when TransformerConstants::STAKEHOLDER_SOURCE_USER_FIELD
          add_user_field_message(humanized_changes, field_label, field_name, config_hash)
        end
      end

      def normalize_stakeholder_source(source)
        return nil if source.nil?
        # Map "ACTIVITY_FORM" to "INITIATOR_FORM" for backward compatibility
        return TransformerConstants::STAKEHOLDER_SOURCE_INITIATOR_FORM if source.to_s == TransformerConstants::STAKEHOLDER_SOURCE_ACTIVITY_FORM
        source
      end

      def add_initiator_form_message(humanized_changes, field_label, form_name, field_name = nil)
        return if form_name.blank?

        display_label = field_label.presence || (field_name ? convert_field_name_to_label(field_name) : nil)
        return if display_label.blank?

        form_field = "#{form_name} > #{display_label}"
        humanized_changes << [I18n.t('journey_activities.added_form_field', form_field: form_field)]
      end

      def add_user_field_message(humanized_changes, field_label, field_name = nil, config_hash = nil)
        display_label = calculate_user_field_label(field_label, field_name, config_hash)
        return if display_label.blank?

        humanized_changes << [I18n.t('journey_activities.added_user_field', user_field: display_label)]
      end

      def add_field_removal_message_by_source(humanized_changes, source, field_label, field_name, config_hash, form_name = nil)
        # Normalize source to handle both "ACTIVITY_FORM" and "INITIATOR_FORM"
        normalized_source = normalize_stakeholder_source(source)

        case normalized_source
        when TransformerConstants::STAKEHOLDER_SOURCE_INITIATOR_FORM
          add_removed_initiator_form_message(humanized_changes, field_label, form_name, field_name)
        when TransformerConstants::STAKEHOLDER_SOURCE_USER_FIELD
          add_removed_user_field_message(humanized_changes, field_label, field_name, config_hash)
        end
      end

      def add_removed_initiator_form_message(humanized_changes, field_label, form_name, field_name = nil)
        return if form_name.blank?

        display_label = field_label.presence || (field_name ? convert_field_name_to_label(field_name) : nil)
        return if display_label.blank?

        form_field = "#{form_name} > #{display_label}"
        humanized_changes << [I18n.t('journey_activities.removed_form_field', form_field: form_field)]
      end

      def add_removed_user_field_message(humanized_changes, field_label, field_name = nil, config_hash = nil)
        display_label = calculate_user_field_label(field_label, field_name, config_hash)
        return if display_label.blank?

        humanized_changes << [I18n.t('journey_activities.removed_user_field', user_field: display_label)]
      end

      def calculate_user_field_label(field_label, field_name, config_hash)
        display_label = field_label.presence

        display_label = extract_from_config_hash(config_hash) if display_label.blank?
        display_label ||= field_name ? convert_field_name_to_label(field_name) : nil
        display_label = apply_conversion_if_needed(display_label, field_label)

        display_label
      end

      def extract_from_config_hash(config_hash)
        return nil unless config_hash&.values&.any? { |v| v.is_a?(Array) }
        config_hash[:fs_user_field_id]&.last || config_hash[TransformerConstants::FIELD_FS_USER_FIELD_ID]&.last
      end

      def apply_conversion_if_needed(display_label, field_label)
        return display_label if field_label.present?
        display_label.present? ? convert_field_name_to_label(display_label) : display_label
      end

      def add_stakeholder_config_description(humanized_changes)
        config = @properties[:stakeholder_config]
        return if config.blank?

        if config.is_a?(Array)
          process_config_array(humanized_changes, config)
        else
          process_config_hash(humanized_changes, config)
        end
      end

      def process_config_array(humanized_changes, config_array)
        config_array.each do |item|
          add_field_message_for_stakeholder(humanized_changes, item)
        end
      end

      def process_config_hash(humanized_changes, config_hash)
        source = @properties[:source]
        case source
        when TransformerConstants::STAKEHOLDER_SOURCE_INITIATOR_FORM
          add_initiator_form_message(humanized_changes, config_hash[:field_label] || config_hash[:field_name], config_hash[:form_name])
        when TransformerConstants::STAKEHOLDER_SOURCE_USER_FIELD
          add_user_field_message(humanized_changes, config_hash[:field_label] || config_hash[:fs_user_field_id])
        end
      end

      def meaningful_changes?(changes)
        Rails.logger.info "JourneyStakeholder#meaningful_changes?: Checking changes=#{changes.inspect}"
        return false if changes.blank?

        is_array_format = array_format_changes?(changes)
        Rails.logger.info "JourneyStakeholder#meaningful_changes?: Format detected - array_format=#{is_array_format}"

        return check_array_format_meaningful_changes(changes) if is_array_format

        check_direct_format_meaningful_changes(changes)
      end

      def check_array_format_meaningful_changes(changes)
        changes.each do |attribute, state_change|
          next unless should_process?(attribute, state_change)
          return true if array_state_change_meaningful?(state_change)
          return true if state_change.is_a?(Hash)
        end
        Rails.logger.info "JourneyStakeholder#meaningful_changes?: No meaningful changes found, returning false"
        false
      end

      def array_state_change_meaningful?(state_change)
        return false unless state_change.is_a?(Array) && state_change.length == 2
        get_value_or_default(state_change[0]) != get_value_or_default(state_change[1])
      end

      def check_direct_format_meaningful_changes(changes)
        meaningful = changes.any? do |attribute, _state_change|
          should_process = should_process_direct_change?(attribute)
          Rails.logger.info "JourneyStakeholder#meaningful_changes?: Checking attribute=#{attribute}, should_process=#{should_process}"
          should_process
        end
        Rails.logger.info "JourneyStakeholder#meaningful_changes?: Result=#{meaningful}"
        meaningful
      end

      def process_changes(humanized_changes, changes)
        Rails.logger.info "JourneyStakeholder#process_changes: Starting with changes=#{changes.inspect}"
        return if changes.blank?

        # Check if there are any meaningful changes
        unless meaningful_changes?(changes)
          Rails.logger.info "JourneyStakeholder#process_changes: No meaningful changes, returning early"
          return
        end

        if array_format_changes?(changes)
          Rails.logger.info "JourneyStakeholder#process_changes: Processing array format changes"
          process_array_format_changes(humanized_changes, changes)
        else
          Rails.logger.info "JourneyStakeholder#process_changes: Processing direct format changes"
          process_direct_format_changes(humanized_changes, changes)
        end
        Rails.logger.info "JourneyStakeholder#process_changes: Completed, humanized_changes count=#{humanized_changes.length}"
      end

      def process_array_format_changes(humanized_changes, changes)
        changes.each do |attribute, state_change|
          next unless should_process?(attribute, state_change)

          if state_change.is_a?(Hash)
            process_hash_state_change(humanized_changes, attribute, state_change)
          else
            process_array_state_change(humanized_changes, attribute, state_change)
          end
        end
      end

      def process_hash_state_change(humanized_changes, attribute, state_change)
        return process_stakeholder_config_hash_change(humanized_changes, attribute, state_change) if stakeholder_config_attribute?(attribute)

        previous_val = @properties[attribute.to_sym]
        process_attribute_change(humanized_changes, attribute, previous_val, state_change)
      end

      def stakeholder_config_attribute?(attribute)
        attribute.to_s == TransformerConstants::FIELD_STAKEHOLDER_CONFIG
      end

      def process_stakeholder_config_hash_change(humanized_changes, attribute, state_change)
        nested_config = get_value_from_hash(state_change, TransformerConstants::FIELD_STAKEHOLDER_CONFIG)
        previous_val = @properties[:stakeholder_config]

        if nested_config.is_a?(Array)
          process_stakeholder_config_change(humanized_changes, previous_val, nested_config)
        else
          process_attribute_change(humanized_changes, attribute, previous_val, state_change)
        end
      end

      def process_array_state_change(humanized_changes, attribute, state_change)
        previous_val = get_value_or_default(state_change[0])
        new_val = get_value_or_default(state_change[1])
        process_attribute_change(humanized_changes, attribute, previous_val, new_val)
      end

      def process_direct_format_changes(humanized_changes, changes)
        Rails.logger.info "JourneyStakeholder#process_direct_format_changes: Processing #{changes.keys.inspect}"
        changes.each do |attribute, new_val|
          should_process = should_process_direct_change?(attribute)
          Rails.logger.info "JourneyStakeholder#process_direct_format_changes: attribute=#{attribute}, should_process=#{should_process}"
          next unless should_process

          previous_val = @properties[attribute.to_sym]
          Rails.logger.info "JourneyStakeholder#process_direct_format_changes: Processing attribute=#{attribute}, previous_val=#{previous_val.inspect}, new_val=#{new_val.inspect}"
          process_attribute_change(humanized_changes, attribute, previous_val, new_val)
        end

        # Note: stakeholder_config is already processed above via process_attribute_change
        # No need to process it again here to avoid duplicates
      end

      def process_stakeholder_config_change(humanized_changes, previous_val, new_val)
        Rails.logger.info "JourneyStakeholder#process_stakeholder_config_change: previous_val=#{previous_val.inspect}, new_val=#{new_val.inspect}"
        route_to_processor(humanized_changes, previous_val, new_val)
      end

      def route_to_processor(humanized_changes, previous_val, new_val)
        Rails.logger.info "JourneyStakeholder#route_to_processor: new_val type=#{new_val.class}, new_val=#{new_val.inspect}"
        case new_val
        when Array
          Rails.logger.info "JourneyStakeholder#route_to_processor: Routing to process_array_stakeholder_config_changes"
          process_array_stakeholder_config_changes(humanized_changes, previous_val, new_val)
        when Hash
          Rails.logger.info "JourneyStakeholder#route_to_processor: Routing to route_hash_processor"
          route_hash_processor(humanized_changes, previous_val, new_val)
        else
          Rails.logger.info "JourneyStakeholder#route_to_processor: No match for Array or Hash, new_val=#{new_val.inspect}"
        end
      end

      def route_hash_processor(humanized_changes, previous_val, new_val)
        Rails.logger.info "JourneyStakeholder#route_hash_processor: new_val=#{new_val.inspect}"
        # Check for nested stakeholder_config array structure: { "stakeholder_config": [...] }
        nested_config_array = new_val[TransformerConstants::FIELD_STAKEHOLDER_CONFIG] ||
                             new_val[:stakeholder_config] ||
                             new_val['stakeholder_config']
        if nested_config_array.is_a?(Array)
          Rails.logger.info "JourneyStakeholder#route_hash_processor: Found nested config array, routing to process_array_stakeholder_config_changes"
          process_array_stakeholder_config_changes(humanized_changes, previous_val, nested_config_array)
        elsif stakeholder_id?(new_val)
          Rails.logger.info "JourneyStakeholder#route_hash_processor: Found stakeholder_id, routing to process_stakeholder_id_change"
          process_stakeholder_id_change(humanized_changes, new_val)
        elsif field_arrays?(new_val)
          Rails.logger.info "JourneyStakeholder#route_hash_processor: Found field arrays, routing to process_field_arrays_in_stakeholder_config"
          process_field_arrays_in_stakeholder_config(humanized_changes, new_val)
        elsif initiator_group_config?(new_val)
          Rails.logger.info "JourneyStakeholder#route_hash_processor: Found agent group config, routing to process_agent_group_config_changes"
          process_initiator_group_config_changes(humanized_changes, previous_val, new_val)
        else
          Rails.logger.info "JourneyStakeholder#route_hash_processor: Routing to process_legacy_config"
          process_legacy_config(humanized_changes, previous_val, new_val)
        end
      end

      def field_arrays?(hash)
        hash.key?(TransformerConstants::FIELD_FIELD_NAME) || hash.key?(TransformerConstants::FIELD_FIELD_LABEL) ||
          hash.key?(:field_name) || hash.key?(:field_label) ||
          hash.key?('field_name') || hash.key?('field_label')
      end

      def stakeholder_id?(hash)
        result = hash.key?(TransformerConstants::FIELD_STAKEHOLDER_ID) || hash.key?(:stakeholder_id) || hash.key?('stakeholder_id')
        result
      end

      def any_key?(hash, key_names)
        key_names.any? do |key_name|
          hash.key?(key_name) || hash.key?(key_name.to_sym) || hash.key?(key_name.to_s)
        end
      end

      def initiator_group_config?(hash)
        key_names = [
          TransformerConstants::FIELD_AGENT_GROUP_TYPE,
          TransformerConstants::FIELD_AGENT_GROUPS,
          TransformerConstants::FIELD_REQUESTER_GROUP_TYPE,
          TransformerConstants::FIELD_REQUESTER_GROUPS
        ]
        any_key?(hash, key_names)
      end

      def get_value_from_hash(hash, constant_key)
        hash[constant_key] || hash[constant_key.to_sym] || hash[constant_key.to_s]
      end

      def type_changed?(type_value)
        return false if type_value.blank?
        return true unless type_value.is_a?(Array) && type_value.length == 2
        type_value[0] != type_value[1]
      end

      def should_process_groups?(group_type)
        return true if group_type.blank?
        !type_changed?(group_type)
      end

      def process_group_type_and_groups(humanized_changes, new_val, type_key, groups_key, type_processor, groups_processor)
        group_type = get_value_from_hash(new_val, type_key)

        type_processor.call(humanized_changes, new_val) if group_type.present?

        groups = get_value_from_hash(new_val, groups_key)
        return if groups.blank?

        return unless should_process_groups?(group_type)

        groups_processor.call(humanized_changes, groups)
      end

      def process_initiator_group_config_changes(humanized_changes, previous_val, new_val)
        process_group_type_and_groups(
          humanized_changes,
          new_val,
          TransformerConstants::FIELD_AGENT_GROUP_TYPE,
          TransformerConstants::FIELD_AGENT_GROUPS,
          ->(hc, nv) { process_agent_group_type_change(hc, nv) },
          ->(hc, groups) { process_agent_groups_change(hc, groups) }
        )

        process_group_type_and_groups(
          humanized_changes,
          new_val,
          TransformerConstants::FIELD_REQUESTER_GROUP_TYPE,
          TransformerConstants::FIELD_REQUESTER_GROUPS,
          ->(hc, nv) { process_requester_group_type_change(hc, nv) },
          ->(hc, groups) { process_requester_groups_change(hc, groups) }
        )
      end

      def process_agent_group_type_change(humanized_changes, config_changes)
        old_type, new_type = extract_and_normalize_agent_type(config_changes)
        return if old_type == new_type

        add_modified_property_message(humanized_changes, old_type, new_type, :agent)
        handle_agent_type_removals(humanized_changes, config_changes, old_type, new_type)
        process_new_agent_type(humanized_changes, config_changes, old_type, new_type)
      end

      def extract_and_normalize_agent_type(config_changes)
        agent_group_type = get_value_from_hash(config_changes, TransformerConstants::FIELD_AGENT_GROUP_TYPE)
        return [nil, nil] if agent_group_type.blank?

        old_type, new_type = normalize_type_array(agent_group_type)
        [normalize_type_value(old_type), normalize_type_value(new_type)]
      end

      def handle_agent_type_removals(humanized_changes, config_changes, old_type, new_type)
        handle_all_agents_removal(humanized_changes, old_type, new_type)
        handle_agent_groups_removal(humanized_changes, config_changes, old_type, new_type)
        handle_agent_workspaces_removal(humanized_changes, config_changes, old_type, new_type)
      end

      def handle_all_agents_removal(humanized_changes, old_type, new_type)
        return unless old_type == TransformerConstants::GROUP_TYPE_ALL_AGENTS && new_type.nil?

        add_message(humanized_changes, 'journey_activities.removed_all_agents')
      end

      def handle_agent_groups_removal(humanized_changes, config_changes, old_type, new_type)
        return unless old_type == TransformerConstants::GROUP_TYPE_AGENT_GROUPS && old_type != new_type

        agent_groups = get_value_from_hash(config_changes, TransformerConstants::FIELD_AGENT_GROUPS)
        return unless agent_groups.present? && agent_groups.is_a?(Array) && agent_groups.length == 2

        old_groups_array = agent_groups[0] || []
        old_group_names = extract_group_names_from_array(old_groups_array)
        return unless old_group_names.any?

        group_names_text = old_group_names.join(', ')
        add_bold_message(humanized_changes, 'journey_activities.removed_agent_groups',
                         group_names: group_names_text)
      end

      def handle_agent_workspaces_removal(humanized_changes, config_changes, old_type, new_type)
        return unless old_type == TransformerConstants::GROUP_TYPE_AGENTS_IN_WORKSPACE && old_type != new_type

        agent_group_workspaces = get_value_from_hash(config_changes, TransformerConstants::FIELD_AGENT_GROUP_WORKSPACES)
        return unless agent_group_workspaces.present? && agent_group_workspaces.is_a?(Hash)

        old_workspace_names = extract_old_workspace_names(agent_group_workspaces)
        return unless old_workspace_names.any?

        new_workspace_names = extract_workspace_names_from_stakeholder_changes(agent_group_workspaces)
        return unless new_workspace_names.empty?

        workspace_names_text = old_workspace_names.join(', ')
        add_bold_message(humanized_changes, 'journey_activities.removed_agent_group_workspaces',
                          workspace_names: workspace_names_text)
      end

      def extract_old_workspace_names(agent_group_workspaces)
        old_workspace_names = []
        agent_group_workspaces.each do |_workspace_id, workspace_data|
          next unless workspace_data.is_a?(Hash)
          name_array = workspace_data[:name] || workspace_data['name']
          next unless name_array.is_a?(Array) && name_array.length == 2

          old_name = name_array[0]
          old_workspace_names << old_name if old_name.present?
        end
        old_workspace_names
      end

      def process_new_agent_type(humanized_changes, config_changes, old_type, new_type)
        case new_type
        when TransformerConstants::GROUP_TYPE_ALL_AGENTS
          humanized_changes << [I18n.t('journey_activities.set_initiators_all_agents')] if old_type.blank?
        when TransformerConstants::GROUP_TYPE_AGENT_GROUPS
          process_new_agent_groups(humanized_changes, config_changes)
        when TransformerConstants::GROUP_TYPE_AGENT_WORKSPACES, TransformerConstants::GROUP_TYPE_AGENTS_IN_WORKSPACE
          process_new_agent_workspaces(humanized_changes, config_changes)
        end
      end

      def process_new_agent_groups(humanized_changes, config_changes)
        agent_groups = get_value_from_hash(config_changes, TransformerConstants::FIELD_AGENT_GROUPS)
        group_names = extract_group_names_from_stakeholder_changes(agent_groups)
        add_group_message(humanized_changes, 'journey_activities.set_initiators_agent_groups', group_names)
      end

      def process_new_agent_workspaces(humanized_changes, config_changes)
        agent_group_workspaces = get_value_from_hash(config_changes, TransformerConstants::FIELD_AGENT_GROUP_WORKSPACES)
        workspace_names = extract_workspace_names_from_stakeholder_changes(agent_group_workspaces)
        add_group_message(humanized_changes, 'journey_activities.set_initiators_agents_in_workspaces', workspace_names)
      end

      def format_type_to_label(type)
        return nil if type.blank?

        case type
        when TransformerConstants::GROUP_TYPE_ALL_AGENTS
          I18n.t('journey_activities.agent_group_type_label.all_agents')
        when TransformerConstants::GROUP_TYPE_AGENT_GROUPS
          I18n.t('journey_activities.agent_group_type_label.agent_groups')
        when TransformerConstants::GROUP_TYPE_AGENT_WORKSPACES, TransformerConstants::GROUP_TYPE_AGENTS_IN_WORKSPACE
          I18n.t('journey_activities.agent_group_type_label.agents_in_workspace')
        else
          type.to_s.humanize
        end
      end

      def format_requester_type_to_label(type)
        return nil if type.blank?

        case type
        when TransformerConstants::GROUP_TYPE_ALL_REQUESTERS
          I18n.t('journey_activities.requester_group_type_label.all_requesters')
        when TransformerConstants::GROUP_TYPE_REQUESTER_GROUPS
          I18n.t('journey_activities.requester_group_type_label.requester_groups')
        else
          type.to_s.humanize
        end
      end

      def process_agent_groups_change(humanized_changes, agent_groups_changes)
        return if agent_groups_changes.blank?

        # Handle array format [old_value, new_value] to detect additions, removals, and modifications
        if agent_groups_changes.is_a?(Array) && agent_groups_changes.length == 2
          process_groups_change_with_diff(humanized_changes, agent_groups_changes, 'journey_activities.set_initiators_agent_groups', 'Agent groups')
        else
          # Fallback to simple extraction for non-array formats
          group_names = extract_group_names_from_stakeholder_changes(agent_groups_changes)
          return if group_names.empty?

          add_group_message(humanized_changes, 'journey_activities.set_initiators_agent_groups', group_names)
        end
      end

      def process_groups_change_with_diff(humanized_changes, groups_changes, translation_key, attribute_name)
        return unless groups_changes.is_a?(Array) && groups_changes.length == 2

        old_groups_array = groups_changes[0] || []
        new_groups_array = groups_changes[1] || []

        old_group_names = extract_group_names_from_array(old_groups_array)
        new_group_names = extract_group_names_from_array(new_groups_array)

        process_group_addition(humanized_changes, translation_key, old_group_names, new_group_names)
        process_group_removal(humanized_changes, attribute_name, old_group_names, new_group_names)
        process_group_modification(humanized_changes, attribute_name, old_group_names, new_group_names)
      end

      def process_group_addition(humanized_changes, translation_key, old_group_names, new_group_names)
        return unless old_group_names.empty? && new_group_names.any?

        add_group_message(humanized_changes, translation_key, new_group_names)
      end

      def process_group_removal(humanized_changes, attribute_name, old_group_names, new_group_names)
        return unless old_group_names.any? && new_group_names.empty?

        add_attribute_change_message(humanized_changes, attribute_name, old_group_names.join(', '), get_none_value)
      end

      def process_group_modification(humanized_changes, attribute_name, old_group_names, new_group_names)
        return unless old_group_names.any? && new_group_names.any? && old_group_names != new_group_names

        add_attribute_change_message(humanized_changes, attribute_name, old_group_names.join(', '), new_group_names.join(', '))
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

      def extract_group_names_from_stakeholder_changes(groups_changes)
        return [] if groups_changes.blank?

        return extract_group_names_from_hash_format(groups_changes) if groups_changes.is_a?(Hash)
        return [] unless groups_changes.is_a?(Array)

        groups_array = normalize_array_input(groups_changes)
        extract_names_from_groups_array(groups_array)
      end

      def normalize_array_input(groups_changes)
        return groups_changes[1] if groups_changes.length == 2
        groups_changes
      end

      def extract_group_names_from_hash_format(groups_changes)
        groups_changes.values.filter_map do |group_data|
          next unless group_data.is_a?(Hash)
          extract_group_name_from_hash(group_data)
        end
      end

      def extract_group_name_from_hash(group_data)
        group_name_array = group_data[:group_name] || group_data['group_name']
        return group_name_array[1] if group_name_array.is_a?(Array) && group_name_array.length == 2
        return group_name_array if group_name_array.is_a?(String)
        nil
      end

      def extract_names_from_groups_array(groups_array)
        return [] unless groups_array.is_a?(Array)

        groups_array.filter_map do |group|
          next unless group.is_a?(Hash)
          group[:group_name] || group['group_name']
        end
      end

      def extract_workspace_names_from_stakeholder_changes(workspaces_changes)
        return [] if workspaces_changes.blank?

        return extract_workspace_names_from_hash_format(workspaces_changes) if workspaces_changes.is_a?(Hash)
        return [] unless workspaces_changes.is_a?(Array)

        workspaces_array = normalize_array_input(workspaces_changes)
        extract_names_from_workspaces_array(workspaces_array)
      end

      def extract_workspace_names_from_hash_format(workspaces_changes)
        workspaces_changes.values.filter_map do |workspace_data|
          next unless workspace_data.is_a?(Hash)
          extract_workspace_name_from_hash(workspace_data)
        end
      end

      def extract_workspace_name_from_hash(workspace_data)
        name_array = workspace_data[:name] || workspace_data['name']
        return name_array[1] if name_array.is_a?(Array) && name_array.length >= 2
        return name_array if name_array.is_a?(String)
        nil
      end

      def extract_names_from_workspaces_array(workspaces_array)
        return [] unless workspaces_array.is_a?(Array)

        workspaces_array.filter_map do |workspace|
          next unless workspace.is_a?(Hash)
          workspace[:name] || workspace['name']
        end
      end

      def process_requester_group_type_change(humanized_changes, config_changes)
        old_type, new_type = extract_and_normalize_requester_type(config_changes)
        return if old_type == new_type

        add_modified_property_message(humanized_changes, old_type, new_type, :requester)
        handle_requester_type_removals(humanized_changes, config_changes, old_type, new_type)
        process_new_requester_type(humanized_changes, config_changes, old_type, new_type)
      end

      def extract_and_normalize_requester_type(config_changes)
        requester_group_type = get_value_from_hash(config_changes, TransformerConstants::FIELD_REQUESTER_GROUP_TYPE)
        return [nil, nil] if requester_group_type.blank?

        old_type, new_type = normalize_type_array(requester_group_type)
        [normalize_type_value(old_type), normalize_type_value(new_type)]
      end

      def normalize_type_array(type_value)
        return type_value if type_value.is_a?(Array) && type_value.length == 2
        [nil, type_value]
      end

      def normalize_type_value(type)
        return nil if type.nil? || type == 'null' || type == ''
        type
      end

      def add_modified_property_message(humanized_changes, old_type, new_type, type_kind)
        old_value = (type_kind == :requester) ? format_requester_type_to_label(old_type) : format_type_to_label(old_type)
        new_value = (type_kind == :requester) ? format_requester_type_to_label(new_type) : format_type_to_label(new_type)

        return unless old_value.present? && new_value.present? && old_value != new_value

        add_message(humanized_changes, 'journey_activities.modified_property_value',
                    { property_name: 'initiator', old_value: old_value, new_value: new_value })
      end

      def handle_requester_type_removals(humanized_changes, config_changes, old_type, new_type)
        handle_all_requesters_removal(humanized_changes, old_type, new_type)
        handle_requester_groups_removal(humanized_changes, config_changes, old_type, new_type)
      end

      def handle_all_requesters_removal(humanized_changes, old_type, new_type)
        return unless old_type == TransformerConstants::GROUP_TYPE_ALL_REQUESTERS && new_type.nil?

        add_message(humanized_changes, 'journey_activities.removed_all_requesters')
      end

      def handle_requester_groups_removal(humanized_changes, config_changes, old_type, new_type)
        return unless old_type == TransformerConstants::GROUP_TYPE_REQUESTER_GROUPS && old_type != new_type

        requester_groups = get_value_from_hash(config_changes, TransformerConstants::FIELD_REQUESTER_GROUPS)
        return unless requester_groups.present? && requester_groups.is_a?(Array) && requester_groups.length == 2

        old_groups_array = requester_groups[0] || []
        old_group_names = extract_group_names_from_array(old_groups_array)
        return unless old_group_names.any?

        group_names_text = old_group_names.join(', ')
        add_bold_message(humanized_changes, 'journey_activities.removed_requester_groups',
                         group_names: group_names_text)
      end

      def process_new_requester_type(humanized_changes, config_changes, old_type, new_type)
        case new_type
        when TransformerConstants::GROUP_TYPE_ALL_REQUESTERS
          humanized_changes << [I18n.t('journey_activities.set_initiators_all_requesters')] if old_type.blank?
        when TransformerConstants::GROUP_TYPE_REQUESTER_GROUPS
          requester_groups = get_value_from_hash(config_changes, TransformerConstants::FIELD_REQUESTER_GROUPS)
          group_names = extract_group_names_from_stakeholder_changes(requester_groups)
          add_group_message(humanized_changes, 'journey_activities.set_initiators_requester_groups', group_names)
        end
      end

      def process_requester_groups_change(humanized_changes, requester_groups_changes)
        return if requester_groups_changes.blank?

        # Handle array format [old_value, new_value] to detect additions, removals, and modifications
        if requester_groups_changes.is_a?(Array) && requester_groups_changes.length == 2
          process_groups_change_with_diff(humanized_changes, requester_groups_changes, 'journey_activities.set_initiators_requester_groups', 'Requester groups')
        else
          # Fallback to simple extraction for non-array formats
          group_names = extract_group_names_from_stakeholder_changes(requester_groups_changes)
          return if group_names.empty?

          add_group_message(humanized_changes, 'journey_activities.set_initiators_requester_groups', group_names)
        end
      end

      def add_group_message(humanized_changes, translation_key, names)
        return if names.blank? || names.empty?

        interpolation_vars = if translation_key.include?('workspaces')
          { workspace_names: names.join(', ') }
        else
          { group_names: names.join(', ') }
        end
        humanized_changes << [I18n.t(translation_key, **interpolation_vars)]
      end

      def process_legacy_config(humanized_changes, previous_val, new_val)
        process_form_field_changes(humanized_changes, previous_val, new_val)
        process_user_field_changes(humanized_changes, previous_val, new_val)
      end

      def process_form_field_changes(humanized_changes, previous_val, new_val)
        return unless previous_val[:form_name] != new_val[:form_name]

        if previous_val[:form_name].present? && new_val[:form_name].blank?
          humanized_changes << [I18n.t('journey_activities.removed_form_field', form_field: previous_val[:form_name])]
        elsif previous_val[:form_name].blank? && new_val[:form_name].present?
          humanized_changes << [I18n.t('journey_activities.added_form_field', form_field: new_val[:form_name])]
        else
          humanized_changes << [I18n.t('journey_activities.modified_user_field', old_field: previous_val[:form_name], new_field: new_val[:form_name])]
        end
      end

      def process_user_field_changes(humanized_changes, previous_val, new_val)
        return unless previous_val[:fs_user_field_id] != new_val[:fs_user_field_id]

        if previous_val[:fs_user_field_id].present? && new_val[:fs_user_field_id].blank?
          humanized_changes << [I18n.t('journey_activities.removed_form_field', form_field: previous_val[:fs_user_field_id])]
        elsif previous_val[:fs_user_field_id].blank? && new_val[:fs_user_field_id].present?
          humanized_changes << [I18n.t('journey_activities.added_user_field', user_field: new_val[:fs_user_field_id])]
        else
          humanized_changes << [I18n.t('journey_activities.modified_user_field', old_field: previous_val[:fs_user_field_id], new_field: new_val[:fs_user_field_id])]
        end
      end

      def process_array_stakeholder_config_changes(humanized_changes, previous_val, new_val)
        # Check if this is a transition array format [old_value, new_value]
        # When array has exactly 2 items and previous_val is a single hash, treat as [old, new] transition
        if new_val.length == 2 && previous_val.is_a?(Hash) && !previous_val.empty?
          # This is a transition format: [old_item, new_item]
          old_item = new_val[0]
          new_item = new_val[1]
          process_item_change(humanized_changes, old_item, type: :remove)

          process_item_change(humanized_changes, new_item, type: :add)
        else
          # Standard array format: list of all items in new state
          prev_array = normalize_to_array(previous_val)
          process_added_items(humanized_changes, new_val, prev_array)
          process_removed_items(humanized_changes, prev_array, new_val)
        end
      end

      def normalize_to_array(value)
        value.is_a?(Array) ? value : [value].compact
      end

      def process_added_items(humanized_changes, new_val, prev_array)
        # Use custom comparison since hash equality might not work as expected
        added_items = new_val.reject { |item| item_in_array?(item, prev_array) }
        added_items.each do |item|
          process_item_change(humanized_changes, item, type: :add)
        end
      end

      def process_removed_items(humanized_changes, prev_array, new_val)
        # Use custom comparison since hash equality might not work as expected
        removed_items = prev_array.reject { |item| item_in_array?(item, new_val) }
        removed_items.each do |item|
          process_item_change(humanized_changes, item, type: :remove)
        end
      end

      def item_in_array?(item, array)
        return false unless item.is_a?(Hash) && array.is_a?(Array)
        # First try Ruby's hash equality (handles symbol/string key differences when hashes are equal)
        return true if array.include?(item)

        # Fall back to custom comparison for cases where keys might be symbols vs strings
        # Compare by source and key identifying fields
        array.any? { |array_item| items_match_by_source?(item, array_item) }
      end

      def items_match_by_source?(item, array_item)
        return false unless array_item.is_a?(Hash)

        item_source = get_normalized_source(item)
        array_source = get_normalized_source(array_item)
        return false unless item_source == array_source

        case item_source
        when TransformerConstants::STAKEHOLDER_SOURCE_USER_FIELD
          user_field_items_match?(item, array_item)
        when TransformerConstants::STAKEHOLDER_SOURCE_INITIATOR_FORM
          initiator_form_items_match?(item, array_item)
        else
          false
        end
      end

      def get_normalized_source(hash)
        source = hash_value(hash, :source)
        normalize_stakeholder_source(source)
      end

      def initiator_form_items_match?(item, array_item)
        item_form = hash_value(item, :form_name)
        item_field = hash_value(item, :field_name) || hash_value(item, :field_label)
        array_form = hash_value(array_item, :form_name)
        array_field = hash_value(array_item, :field_name) || hash_value(array_item, :field_label)

        item_form == array_form && item_field == array_field
      end

      def hash_value(hash, key)
        hash[key] || hash[key.to_s]
      end

      def user_field_items_match?(item, array_item)
        return true if stakeholder_ids_match?(item, array_item)
        return true if field_ids_match?(item, array_item)
        return true if normalized_field_identifiers_match?(item, array_item)

        false
      end

      def stakeholder_ids_match?(item, array_item)
        item_id = hash_value(item, :stakeholder_id)
        array_id = hash_value(array_item, :stakeholder_id)
        item_id.present? && array_id.present? && item_id == array_id
      end

      def field_ids_match?(item, array_item)
        item_id = hash_value(item, :fs_user_field_id)
        array_id = hash_value(array_item, :fs_user_field_id)
        item_id.present? && array_id.present? && item_id == array_id
      end

      def normalized_field_identifiers_match?(item, array_item)
        item_label = hash_value(item, :field_label)
        array_label = hash_value(array_item, :field_label)
        item_field_id = hash_value(item, :fs_user_field_id)
        array_field_id = hash_value(array_item, :fs_user_field_id)

        return true if labels_match?(item_label, array_label)
        return true if label_matches_field_id?(item_label, array_field_id)
        return true if label_matches_field_id?(item_field_id, array_label)

        false
      end

      def labels_match?(item_label, array_label)
        return false unless item_label.present? && array_label.present?
        normalize_field_identifier(item_label) == normalize_field_identifier(array_label)
      end

      def label_matches_field_id?(label, field_id)
        return false unless label.present? && field_id.present?
        normalize_field_identifier(label) == normalize_field_identifier(field_id)
      end

      def normalize_field_identifier(identifier)
        return nil if identifier.blank?
        # Convert to string, downcase, and replace spaces/underscores consistently
        identifier.to_s.downcase.gsub(/[\s_-]+/, '_').gsub(/[^a-z0-9_]/, '')
      end

      def process_item_change(humanized_changes, item, type:)
        source = item[:source] || item['source']
        # Normalize source to handle ACTIVITY_FORM
        normalized_source = normalize_stakeholder_source(source)

        case normalized_source
        when TransformerConstants::STAKEHOLDER_SOURCE_INITIATOR_FORM
          process_initiator_form_change(humanized_changes, item, type)
        when TransformerConstants::STAKEHOLDER_SOURCE_USER_FIELD
          process_user_field_change(humanized_changes, item, type)
        end
      end

      def process_initiator_form_change(humanized_changes, item, type)
        field_label = item[:field_label] || item[:field_name]
        form_name = item[:form_name]
        return if field_label.blank? || form_name.blank?

        form_field = "#{form_name} > #{field_label}"
        translation_key = (type == :add) ? 'journey_activities.added_form_field' : 'journey_activities.removed_form_field'
        humanized_changes << [I18n.t(translation_key, form_field: form_field)]
      end

      def process_user_field_change(humanized_changes, item, type)
        field_label = item[:field_label] || item[:fs_user_field_id]
        return if field_label.blank?

        translation_key = (type == :add) ? 'journey_activities.added_user_field' : 'journey_activities.removed_user_field'
        humanized_changes << [I18n.t(translation_key, user_field: field_label)]
      end

      def process_field_arrays_in_stakeholder_config(humanized_changes, stakeholder_config)

        field_name_array = stakeholder_config[TransformerConstants::FIELD_FIELD_NAME] || stakeholder_config[:field_name]
        field_label_array = stakeholder_config[TransformerConstants::FIELD_FIELD_LABEL] || stakeholder_config[:field_label]

        return unless valid_field_array?(field_name_array)

        old_field_name = field_name_array[0]
        new_field_name = field_name_array[1]

        process_field_name_change(humanized_changes, old_field_name, new_field_name, field_label_array, stakeholder_config)
      end

      def valid_field_array?(array)
        array.is_a?(Array) && array.length == 2
      end

      def process_field_name_change(humanized_changes, old_name, new_name, label_array, stakeholder_config = {})
        # Handle field addition (old is null, new is present)
        if old_name.blank? && new_name.present?
          new_display = get_display_name(new_name, label_array, 1)
          return if new_display.blank?

          # Get source and form_name from stakeholder_config to determine message type
          source = get_source_from_config(stakeholder_config)
          form_name = get_form_name_from_config(stakeholder_config)

          add_field_message_by_source(humanized_changes, source, new_display, new_name, {}, form_name)
          return
        end

        # Handle field removal (old is present, new is null)
        if old_name.present? && new_name.blank?
          old_display = get_display_name(old_name, label_array, 0)
          return if old_display.blank?

          # Get source and form_name from stakeholder_config to determine message type
          # For removal, we need to get the old values from the array format
          source = get_old_source_from_config(stakeholder_config) || get_source_from_config(stakeholder_config)
          form_name = get_old_form_name_from_config(stakeholder_config) || get_form_name_from_config(stakeholder_config)

          add_field_removal_message_by_source(humanized_changes, source, old_display, old_name, {}, form_name)
          return
        end

        # Handle field modification (both old and new are present)
        return unless valid_field_change?(old_name, new_name)

        old_display = get_display_name(old_name, label_array, 0)
        new_display = get_display_name(new_name, label_array, 1)
        add_field_modification_message(humanized_changes, old_display, new_display)
      end

      def valid_field_change?(old_name, new_name)
        old_name.present? && new_name.present? && old_name != new_name
      end

      def extract_value_from_hash(hash, constant_key)
        hash[constant_key] || hash[constant_key.to_sym] || hash[constant_key.to_s]
      end

      def extract_array_value(array_value, prefer_new, allow_non_array: true)
        return array_value if allow_non_array && !array_value.is_a?(Array)
        return nil unless array_value.is_a?(Array)
        return array_value[prefer_new ? 1 : 0] if array_value.length >= 2
        prefer_new ? array_value.last : array_value.first
      end

      def get_value_from_config_with_fallback(stakeholder_config, constant_key, prefer_new: true, allow_non_array: true, use_fallback: true)
        # First try from the changes hash
        value = extract_value_from_hash(stakeholder_config, constant_key)
        if value.present?
          extracted = extract_array_value(value, prefer_new, allow_non_array: allow_non_array)
          return extracted if extracted.present? || (allow_non_array && !value.is_a?(Array))
        end

        return nil unless use_fallback

        # Fallback to properties using .dig for safe navigation
        value = @properties.dig(:stakeholder_config, constant_key) ||
                @properties.dig(:stakeholder_config, constant_key.to_sym) ||
                @properties.dig(:stakeholder_config, constant_key.to_s)
        return nil if value.blank?

        extract_array_value(value, prefer_new, allow_non_array: allow_non_array)
      end

      def get_source_from_config(stakeholder_config)
        get_value_from_config_with_fallback(stakeholder_config, TransformerConstants::FIELD_SOURCE, prefer_new: true)
      end

      def get_form_name_from_config(stakeholder_config)
        get_value_from_config_with_fallback(stakeholder_config, TransformerConstants::FIELD_FORM_NAME, prefer_new: true)
      end

      def get_old_source_from_config(stakeholder_config)
        get_value_from_config_with_fallback(stakeholder_config, TransformerConstants::FIELD_SOURCE, prefer_new: false, allow_non_array: false, use_fallback: false)
      end

      def get_old_form_name_from_config(stakeholder_config)
        get_value_from_config_with_fallback(stakeholder_config, TransformerConstants::FIELD_FORM_NAME, prefer_new: false, allow_non_array: false, use_fallback: false)
      end

      def get_display_name(field_name, label_array, index)
        return nil if field_name.blank?

        field_label = label_array&.is_a?(Array) ? label_array[index] : nil
        field_label.presence || convert_field_name_to_label(field_name)
      end

      def add_field_modification_message(humanized_changes, old_display, new_display)
        form_name = @properties.dig(:stakeholder_config, :form_name) || TransformerConstants::DEFAULT_FORM_NAME
        old_form_field = "#{form_name} > #{old_display}"
        new_form_field = "#{form_name} > #{new_display}"
        humanized_changes << [I18n.t('journey_activities.modified_form_field', old_field: old_form_field, new_field: new_form_field)]
      end

      def process_stakeholder_id_change(humanized_changes, stakeholder_config)
        Rails.logger.info "JourneyStakeholder#process_stakeholder_id_change: stakeholder_config=#{stakeholder_config.inspect}"
        stakeholder_id_array = stakeholder_config[TransformerConstants::FIELD_STAKEHOLDER_ID] ||
                               stakeholder_config[:stakeholder_id] ||
                               stakeholder_config['stakeholder_id']
        Rails.logger.info "JourneyStakeholder#process_stakeholder_id_change: stakeholder_id_array=#{stakeholder_id_array.inspect}, valid=#{valid_field_array?(stakeholder_id_array)}"
        return unless valid_field_array?(stakeholder_id_array)

        old_id = stakeholder_id_array[0]
        new_id = stakeholder_id_array[1]
        Rails.logger.info "JourneyStakeholder#process_stakeholder_id_change: old_id=#{old_id}, new_id=#{new_id}"
        process_stakeholder_id_modification(humanized_changes, old_id, new_id)
      end

      def process_stakeholder_id_modification(humanized_changes, old_id, new_id)
        Rails.logger.info "JourneyStakeholder#process_stakeholder_id_modification: old_id=#{old_id}, new_id=#{new_id}, valid=#{valid_stakeholder_change?(old_id, new_id)}"
        return unless valid_stakeholder_change?(old_id, new_id)

        old_title = get_stakeholder_title(old_id)
        new_title = get_stakeholder_title(new_id)
        Rails.logger.info "JourneyStakeholder#process_stakeholder_id_modification: old_title=#{old_title}, new_title=#{new_title}"
        add_stakeholder_modification_message(humanized_changes, old_id, new_id, old_title, new_title)
        Rails.logger.info "JourneyStakeholder#process_stakeholder_id_modification: Added message, humanized_changes count=#{humanized_changes.length}"
      end

      def valid_stakeholder_change?(old_id, new_id)
        old_id.present? && new_id.present? && old_id != new_id
      end

      def add_stakeholder_modification_message(humanized_changes, old_id, new_id, old_title, new_title)
        if old_title.present? && new_title.present?
          humanized_changes << [I18n.t('journey_activities.modified_stakeholder', old_stakeholder: old_title, new_stakeholder: new_title)]
        else
          humanized_changes << [I18n.t('journey_activities.modified_stakeholder', old_stakeholder: old_id, new_stakeholder: new_id)]
        end
      end

      def get_stakeholder_title(stakeholder_id)
        # Get stakeholder title from additional_properties
        additional_properties = @entry.dig(:content, :additional_properties)
        return nil if additional_properties.blank?

        stakeholders = additional_properties[:stakeholders] || additional_properties[TransformerConstants::FIELD_STAKEHOLDERS]
        return nil if stakeholders.blank?

        stakeholder = stakeholders[stakeholder_id.to_s] || stakeholders[stakeholder_id] || stakeholders[stakeholder_id.to_s.to_sym]
        title = stakeholder&.dig(:title) || stakeholder&.dig(TransformerConstants::FIELD_TITLE)
        title
      end

      def convert_field_name_to_label(field_name)
        return field_name if field_name.blank?
        # Dynamic conversion for any field name
        if field_name.include?('_')
          # Handle snake_case by converting to title case
          field_name.split('_').map(&:capitalize).join(' ')
        else
          # Fallback: humanize the field name
          field_name.humanize
        end
      end

      def process_source_change_fields(humanized_changes, old_source, new_source)
        changes = @entry.dig(:content, :changes)
        return if stakeholder_config_in_changes?(changes)

        stakeholder_config_changes = get_stakeholder_config_changes_array(changes)
        return if stakeholder_config_changes.blank?

        process_field_changes(humanized_changes, stakeholder_config_changes, old_source, new_source)
      end

      def stakeholder_config_in_changes?(changes)
        changes.key?(:stakeholder_config) || changes.key?('stakeholder_config') ||
          changes.key?(TransformerConstants::FIELD_STAKEHOLDER_CONFIG)
      end

      def get_stakeholder_config_changes_array(changes)
        stakeholder_config = changes.dig(:stakeholder_config) || changes['stakeholder_config']
        return nil if stakeholder_config.blank?

        # Check if stakeholder_config is a hash with nested stakeholder_config key
        if stakeholder_config.is_a?(Hash)
          stakeholder_config_changes = stakeholder_config[:stakeholder_config] || stakeholder_config['stakeholder_config']
        else
          stakeholder_config_changes = stakeholder_config
        end

        return nil unless stakeholder_config_changes.present? && stakeholder_config_changes.is_a?(Array)
        stakeholder_config_changes
      end

      def process_field_changes(humanized_changes, stakeholder_config_changes, old_source, new_source)
        removed_field = find_field_by_source(stakeholder_config_changes, old_source)
        process_removed_field(humanized_changes, removed_field, old_source) if removed_field.present?

        added_field = find_field_by_source(stakeholder_config_changes, new_source)
        return if added_field.blank?

        process_added_field(humanized_changes, added_field, new_source)
      end

      def find_field_by_source(stakeholder_config_changes, source)
        stakeholder_config_changes.find { |item| item[:source] == source || item['source'] == source }
      end

      def process_added_field(humanized_changes, field, source)
        case source
        when TransformerConstants::STAKEHOLDER_SOURCE_USER_FIELD
          field_name = field[:field_label] || field[:fs_user_field_id]
          field_name = convert_field_name_to_label(field_name) if field_name.present? && field[:field_label].blank?
          humanized_changes << [I18n.t('journey_activities.added_user_field', user_field: field_name)] if field_name.present?
        when TransformerConstants::STAKEHOLDER_SOURCE_INITIATOR_FORM
          field_label = field[:field_label] || field[:field_name]
          form_name = field[:form_name]
          if field_label.present? && form_name.present?
            form_field = "#{form_name} > #{field_label}"
            humanized_changes << [I18n.t('journey_activities.added_form_field', form_field: form_field)]
          end
        end
      end

      def process_removed_field(humanized_changes, field, source)
        case source
        when TransformerConstants::STAKEHOLDER_SOURCE_USER_FIELD
          field_name = field[:field_label] || field[:fs_user_field_id]
          field_name = convert_field_name_to_label(field_name) if field_name.present? && field[:field_label].blank?
          humanized_changes << [I18n.t('journey_activities.removed_user_field', user_field: field_name)] if field_name.present?
        when TransformerConstants::STAKEHOLDER_SOURCE_INITIATOR_FORM
          field_label = field[:field_label] || field[:field_name]
          form_name = field[:form_name]
          if field_label.present? && form_name.present?
            form_field = "#{form_name} > #{field_label}"
            humanized_changes << [I18n.t('journey_activities.removed_form_field', form_field: form_field)]
          end
        end
      end

      def format_stakeholder_source(source)
        return nil if source.nil?

        source_str = source.to_s
        # Handle edge case where to_s might return nil (e.g., in mocks)
        return source if source_str.nil?
        return source if source_str.empty?

        mapped = TransformerConstants::STAKEHOLDER_SOURCE_MAP[source_str.upcase]
        return mapped if mapped

        # Return original source if not in map
        source
      end
    end
  end
end
