# frozen_string_literal: true

module AuditLog
  module Transformers
    module AuditLogHelpers
      extend ActiveSupport::Concern

      # Common constants
      COMMON_IGNORE_KEYS = %w[created_at updated_at created_by updated_by ip_address account_id id is_latest is_deleted skip_api_name_generation].freeze

      # Field type mappings - using constants and translations

      # Data source mappings - using constants and translations

      included do
        def humanize_state_changes(action, changes)
          # Map string actions to symbols for compatibility
          action = case action.to_s
                   when 'delete' then :destroy
                   when 'create' then :create
                   when 'update' then :update
                   else action.to_sym
          end

          super(action, changes)
        end

        def humanize_destroy(humanized_changes)

          # Get the object type and name for the translation
          object_type = self.class.name.demodulize.underscore
          object_name = get_object_name_for_destroy

          Rails.logger.debug "Destroying #{object_type}: #{object_name}"

          # Map object types to translation keys and parameter names
          translation_config = {
            'journey_stakeholder' => { key: 'journey_activities.deleted_stakeholder', param: :stakeholder_name },
            'journey_phase' => { key: 'journey_activities.deleted_phase', param: :phase_name },
            'journey' => { key: 'journey_activities.deleted_the_journey', param: :journey_name },
            'activity' => { key: 'journey_activities.deleted_activity', param: :activity_name }
          }

          config = translation_config[object_type]
          return [] unless config

          humanized_changes << [I18n.t(config[:key], config[:param] => object_name)]
        end

        def humanize_create(humanized_changes)

          # Get object name and type
          object_name = get_object_name_for_create
          object_type = self.class.name.demodulize.underscore

          Rails.logger.debug "Creating #{object_type}: #{object_name}"

          # Add main creation message
          add_creation_message(humanized_changes, object_type, object_name)

          # Add object name setting message
          add_object_name_message(humanized_changes, object_type, object_name)

          # Call transformer-specific create logic
          process_transformer_specific_create(humanized_changes)

          Rails.logger.debug "Created #{object_type} with #{humanized_changes.length} messages"
        end

        private

        def get_object_name_for_destroy
          # Journey stakeholder uses :title, others use :name
          @properties[:title] || @properties[:name]
        end

        def get_object_name_for_create
          # Journey stakeholder uses :title, others use :name
          @properties[:title] || @properties[:name]
        end

        def add_creation_message(humanized_changes, object_type, object_name)
          creation_config = {
            'journey_stakeholder' => { key: 'journey_activities.added_stakeholder', param: :stakeholder_name },
            'journey_phase' => { key: 'journey_activities.created_phase', param: :phase_name },
            'journey' => { key: 'journey_activities.created_the_journey', param: :journey_name },
            'activity' => { key: 'journey_activities.created_activity', param: :activity_name }
          }

          config = creation_config[object_type]
          return unless config

          humanized_changes << [I18n.t(config[:key], config[:param] => object_name)]
        end

        def add_object_name_message(humanized_changes, object_type, object_name)
          name_config = {
            'journey_stakeholder' => { key: 'journey_activities.set_stakeholder_title', param: :stakeholder_title },
            'journey_phase' => { key: 'journey_activities.set_phase_name', param: :phase_name },
            'journey' => { key: 'journey_activities.set_journey_name', param: :journey_name },
            'activity' => { key: 'journey_activities.set_activity_name', param: :activity_name }
          }

          config = name_config[object_type]
          return unless config

          humanized_changes << [I18n.t(config[:key], config[:param] => object_name)]
        end

        def process_transformer_specific_create(humanized_changes)
          # Default implementation - transformers can override this method
          # for their specific create logic
        end

        def humanize_update(humanized_changes, changes)

          # Get object name and type for logging
          object_name = get_object_name_for_create
          object_type = self.class.name.demodulize.underscore
          # Store initial count to check if any specific changes were processed
          initial_count = humanized_changes.length

          # Call transformer-specific update logic
          result = process_transformer_specific_update(humanized_changes, changes)

          # If transformer returns early (e.g., for system-only changes), respect that
          return result if result == []

          # Add main update message if changes were processed
          add_main_update_message(humanized_changes, object_type, object_name, initial_count)

          Rails.logger.debug "Updated #{object_type} with #{humanized_changes.length - initial_count} new messages"
        end

        def process_transformer_specific_update(humanized_changes, changes)
          # Default implementation - transformers can override this method
          # for their specific update logic
          begin
            process_changes(humanized_changes, changes)
          rescue => e
            Rails.logger.error "Error processing changes: #{e.message}"
            Rails.logger.error e.backtrace.first(5).join("\n")
            # Add error message to humanized changes
            humanized_changes << ["[Processing Error: #{e.message}]"]
          end
        end

        def add_main_update_message(humanized_changes, object_type, object_name, initial_count)
          # Check if transformer wants to always add the message (like journey_phase)
          if always_add_update_message?
            add_update_message_always(humanized_changes, object_type, object_name)
            return
          end

          # Only add main update message if changes were processed
          return unless humanized_changes.length > initial_count

          add_update_message_conditional(humanized_changes, object_type, object_name)
        end

        def always_add_update_message?
          # Default: only add if changes were processed
          # Transformers can override this method
          false
        end

        def add_update_message_always(humanized_changes, object_type, object_name)
          update_config = {
            'journey_stakeholder' => { key: 'journey_activities.updated_stakeholder', param: :stakeholder_name },
            'journey_phase' => { key: 'journey_activities.updated_phase', param: :phase_name },
            'journey' => { key: 'journey_activities.updated_the_journey', param: :journey_name },
            'activity' => { key: 'journey_activities.updated_activity', param: :activity_name }
          }

          config = update_config[object_type]
          return unless config

          # Add message at the end (always)
          humanized_changes << [I18n.t(config[:key], config[:param] => object_name)]
        end

        def add_update_message_conditional(humanized_changes, object_type, object_name)
          update_config = {
            'journey_stakeholder' => { key: 'journey_activities.updated_stakeholder', param: :stakeholder_name },
            'journey_phase' => { key: 'journey_activities.updated_phase', param: :phase_name },
            'journey' => { key: 'journey_activities.updated_the_journey', param: :journey_name },
            'activity' => { key: 'journey_activities.updated_activity', param: :activity_name }
          }

          config = update_config[object_type]
          return unless config

          # Add message at the beginning (conditional)
          humanized_changes.unshift([I18n.t(config[:key], config[:param] => object_name)])
        end

        def object_name(properties)
          # Default implementation - transformers can override
          properties[:name] || properties[:title]
        end

        def object_linkable?
          # Default implementation - transformers can override
          true
        end

        # Common processing methods
        def should_process?(attribute, state_change)
          attribute = attribute.to_s.downcase
          return false unless super(attribute, state_change)
          return false if ignore_keys.include?(attribute)
          true
        end

        def get_none_value
          TransformerConstants::NONE
        end

        def array_format_changes?(changes)
          changes.is_a?(Hash) && changes.values.any? { |v| v.is_a?(Array) && v.length == 2 }
        end

        def meaningful_changes?(changes)
          return false if changes.blank?

          # Check for meaningful changes in array format
          if array_format_changes?(changes)
            changes.each do |attribute, state_change|
              next unless should_process?(attribute, state_change)
              return true if state_change.is_a?(Array) && state_change.length == 2 &&
                            get_value_or_default(state_change[0]) != get_value_or_default(state_change[1])
            end
          else
            # For non-array format, check if any changes exist
            changes.any? { |attribute, state_change| should_process?(attribute, state_change) }
          end

          false
        end

        def process_changes(humanized_changes, changes)
          return if changes.blank?

          processed_count = 0
          changes.each do |attribute, state_change|
            next unless should_process?(attribute, state_change)

            processed_count += 1
            Rails.logger.debug "Processing change: #{attribute}"

            if state_change.is_a?(Hash)
              process_attribute_change(humanized_changes, attribute, nil, state_change)
            else
              previous_val = get_value_or_default(state_change[0])
              new_val = get_value_or_default(state_change[1])
              process_attribute_change(humanized_changes, attribute, previous_val, new_val)
            end
          end

          Rails.logger.debug "Processed #{processed_count} changes" if processed_count > 0
        end

        def process_attribute_change(humanized_changes, attribute, previous_val, new_val)
          # Default implementation - transformers can override this method
          # for their specific attribute change processing
          attribute_name = attribute_translation(attribute)
          add_bold_message(humanized_changes, 'journey_activities.modified_property_value',
            property_name: attribute_name, old_value: previous_val, new_value: new_val)
        end

        def ignore_keys
          # Default implementation - transformers can override this method
          # to provide their specific ignore keys
          COMMON_IGNORE_KEYS
        end

        def sanitize_html_content(html_content)
          return '' if html_content.blank?

          Helpdesk::HtmlSanitizer.plain(html_content)
        end

        def format_field_name(field_name)
          return field_name if field_name.blank?

          # Remove cf_ prefix and humanize
          field_name.to_s.gsub(/^cf_/, '').humanize
        end

        def get_field_type_name(field_type_id)
          return "Field Type #{field_type_id}" if field_type_id.blank?

          # Get the field type token from constants
          field_type_token = ServiceFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY[field_type_id]
          return "Field Type #{field_type_id}" unless field_type_token

          # Get the translation key
          translation_key = "form_service.field_types.#{field_type_token}"

          # Return the translated name
          I18n.t(translation_key, default: "Field Type #{field_type_id}")
        end

        def get_data_source_name(data_source_id)
          return "Data Source #{data_source_id}" if data_source_id.blank?

          # Get the data source token from constants
          data_source_token = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[data_source_id]
          return "Data Source #{data_source_id}" unless data_source_token

          # Get the translation key
          translation_key = "lookup_fields.data_src.#{data_source_token}"

          # Return the translated name
          I18n.t(translation_key, default: "Data Source #{data_source_id}")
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

        def get_value_or_default(value)
          value.nil? ? get_none_value : value
        end

        def format_condition_value(value)
          return get_none_value if value.nil?

          if value.is_a?(Array)
            value.map(&:to_s).join(', ')
          else
            value.to_s
          end
        end

        def format_condition_text(condition)
          return get_none_value unless condition.present? && condition.is_a?(Hash)

          field_label = extract_field_label_from_condition(condition)
          operator = condition[:operator] || condition['operator']
          value = condition[:value] || condition['value']

          format_condition_by_operator(field_label, operator, value)
        end

        private

        def extract_field_label_from_condition(condition)
          field_label = condition[:field_label] || condition['field_label']
          field_label ||= condition[:field_name] || condition['field_name']
          field_label = format_field_name(field_label) if field_label.present?
          field_label
        end

        def format_condition_by_operator(field_label, operator, value)
          operator_downcase = operator&.downcase

          return format_empty_operator(field_label, operator_downcase) if /^(is_)?empty$/.match?(operator_downcase)
          return format_equals_operator(field_label, operator_downcase, value) if /^not?_equals$/.match?(operator_downcase)
          return format_includes_operator(field_label, operator_downcase, value) if /^not?_includes$/.match?(operator_downcase)
          return format_comparison_operator(field_label, operator_downcase, value) if /^greater_than|less_than$/.match?(operator_downcase)
          return format_string_operator(field_label, operator_downcase, value) if /^starts_with|ends_with|not?_contains|contains$/.match?(operator_downcase)

          format_default_operator(field_label, operator, value, operator_downcase)
        end

        def format_empty_operator(field_label, operator)
          if operator == 'is_empty'
            "#{field_label} is empty"
          else
            "#{field_label} is not empty"
          end
        end

        def format_equals_operator(field_label, operator, value)
          formatted_value = format_condition_value(value)
          if operator == 'equals'
            "#{field_label} is #{formatted_value}"
          else
            "#{field_label} is not #{formatted_value}"
          end
        end

        def format_includes_operator(field_label, operator, value)
          formatted_value = format_condition_value(value)
          if operator == 'includes'
            "#{field_label} includes #{formatted_value}"
          else
            "#{field_label} does not include #{formatted_value}"
          end
        end

        def format_comparison_operator(field_label, operator, value)
          formatted_value = format_condition_value(value)
          comparison_type = if operator == 'greater_than'
            'greater than'
          else
            'less than'
          end
          "#{field_label} is #{comparison_type} #{formatted_value}"
        end

        def format_string_operator(field_label, operator, value)
          formatted_value = format_condition_value(value)
          text_template_for_string_operator(field_label, operator, formatted_value)
        end

        def text_template_for_string_operator(field_label, operator, value)
          templates = {
            'starts_with' => "#{field_label} starts with #{value}",
            'ends_with' => "#{field_label} ends with #{value}",
            'contains' => "#{field_label} contains #{value}",
            'not_contains' => "#{field_label} does not contain #{value}"
          }
          templates[operator]
        end

        def format_default_operator(field_label, operator, value, operator_downcase)
          return "#{field_label} is #{format_condition_value(value)}" if operator_downcase == 'is'
          return field_label if operator.blank?

          "#{field_label} #{operator.to_s.humanize.downcase} #{format_condition_value(value)}"
        end

        # Common logging helpers
        def log_debug(message, data = nil)
          Rails.logger.info "#{self.class.name}: #{message}"
          Rails.logger.info "#{self.class.name}: #{data}" if data
        end

        def log_processing_start(operation, data = nil)
          log_debug("Starting #{operation}", data)
        end

        def log_processing_end(operation, result = nil)
          log_debug("Completed #{operation}", result)
        end

        def log_skip_reason(reason, data = nil)
          log_debug("Skipping: #{reason}", data)
        end

        def log_change_processed(change_type, old_val, new_val)
          log_debug("Processed #{change_type} change: #{old_val} -> #{new_val}")
        end

        # Common validation helpers
        def should_skip_system_only_changes?(changes)
          return false if changes.blank?

          system_attributes = %w[version status]
          meaningful_changes = changes.keys.reject { |key| system_attributes.include?(key.to_s.downcase) }
          meaningful_changes.empty?
        end

        def array_format_change?(value)
          value.is_a?(Array) && value.length == 2
        end

        def hash_format_change?(value)
          value.is_a?(Hash) && !value.empty?
        end

        # Common processing helpers
        def process_array_change(humanized_changes, attribute, old_val, new_val, translation_key, interpolation_vars = {})
          return if old_val == new_val

          default_vars = { old_value: "<b>#{old_val}</b>", new_value: "<b>#{new_val}</b>" }
          humanized_changes << [I18n.t(translation_key, **default_vars.merge(interpolation_vars))]
          log_change_processed(attribute, old_val, new_val)
        end

        def process_removal_change(humanized_changes, attribute, old_val, translation_key, interpolation_vars = {})
          return if old_val.blank?

          default_vars = { value: "<b>#{old_val}</b>" }
          humanized_changes << [I18n.t(translation_key, **default_vars.merge(interpolation_vars))]
          log_debug("Processed #{attribute} removal: #{old_val}")
        end

        def process_addition_change(humanized_changes, attribute, new_val, translation_key, interpolation_vars = {})
          return if new_val.blank?

          default_vars = { value: "<b>#{new_val}</b>" }
          humanized_changes << [I18n.t(translation_key, default_vars.merge(interpolation_vars))]
          log_debug("Processed #{attribute} addition: #{new_val}")
        end

        # Common name resolution helpers
        def resolve_name_from_associations(id, association_key, name_key = :name)
          return get_none_value if id.blank?

          associations = @entry.dig(:content, :associations)
          return get_none_value unless associations&.dig(association_key, id.to_s)

          associations[association_key][id.to_s][name_key] || get_none_value
        end

        def resolve_name_from_additional_properties(id, property_key, name_key = :name)
          return get_none_value if id.blank?

          additional_properties = @entry.dig(:content, :additional_properties)
          return get_none_value unless additional_properties

          # Convert to with_indifferent_access to handle both symbol and string keys
          additional_properties = additional_properties.with_indifferent_access
          property_data = additional_properties[property_key]
          return get_none_value unless property_data

          property_data = property_data.with_indifferent_access
          item_data = property_data[id.to_s]
          return get_none_value unless item_data

          item_data = item_data.with_indifferent_access
          item_data[name_key] || item_data[name_key.to_s] || get_none_value
        end

        def resolve_name_with_fallback(id, primary_key, primary_name_key, fallback_key, fallback_name_key)
          result = resolve_name_from_associations(id, primary_key, primary_name_key)
          return result unless result == get_none_value

          resolve_name_from_additional_properties(id, fallback_key, fallback_name_key)
        end

        # Common message generation helpers
        def add_message(humanized_changes, translation_key, interpolation_vars = {})
          begin
            humanized_changes << [I18n.t(translation_key, **interpolation_vars)]
          rescue => e
            Rails.logger.error "Translation error for key '#{translation_key}': #{e.message}"
            humanized_changes << ["[Translation Error: #{translation_key}]"]
          end
        end

        def add_bold_message(humanized_changes, translation_key, interpolation_vars = {})
          bold_vars = interpolation_vars.transform_values { |v| "<b>#{v}</b>" }
          add_message(humanized_changes, translation_key, bold_vars)
        end

        def add_attribute_change_message(humanized_changes, attribute_name, old_value, new_value)
          return if old_value == new_value

          if old_value.nil?
            add_bold_message(humanized_changes, 'audit_log.jolt_common.description.set_attribute_as',
              attribute_name: attribute_name, attribute_val: new_value)
          else
            add_bold_message(humanized_changes, 'audit_log.jolt_common.description.update',
              field: attribute_name, previous_val: old_value, new_val: new_value)
          end
        end

        def add_conditional_message(humanized_changes, condition, translation_key, interpolation_vars = {})
          return unless condition
          add_message(humanized_changes, translation_key, interpolation_vars)
        end

        # Common processing patterns
        def process_simple_change(humanized_changes, old_val, new_val, translation_key, interpolation_vars = {})
          return if old_val == new_val
          add_bold_message(humanized_changes, translation_key, interpolation_vars.merge(
            old_value: old_val, new_value: new_val
          ))
        end

        def process_array_contacts(contacts, contact_type, humanized_changes, translation_key)
          return if contacts.blank?

          contact_names = Array(contacts).filter_map do |contact|
            name = build_contact_name(contact, contact_type)
            name.presence
          end
          return if contact_names.empty?

          key = recipients_key_for(contact_type)
          add_message(humanized_changes, translation_key, key => contact_names.join(', '))
        end

        def build_contact_name(contact, contact_type)
          return unless contact.is_a?(Hash)

          return get_email_contact_name(contact[:id], contact_type) if contact[:id].present?
          return contact[:email] if contact[:email].present?
        end

        def recipients_key_for(contact_type)
          (contact_type == 'email_cc') ? :cc_recipients : :recipients
        end

        def process_single_contact(contact, contact_type, humanized_changes, translation_key)
          return unless contact.present? && contact.is_a?(Hash) && contact[:id].present?

          contact_name = get_email_contact_name(contact[:id], contact_type)
          return if contact_name.blank?

          interpolation_vars = if contact_type == 'email_from'
            { sender: contact_name }
          else
            { recipient: contact_name }
          end
          add_message(humanized_changes, translation_key, interpolation_vars)
        end

        # Common field processing
        def process_field_property(humanized_changes, field_data, property_key, translation_key, interpolation_key = :value)
          property_value = field_data[property_key]&.last || field_data[property_key.to_s]&.last
          return if property_value.blank?

          add_message(humanized_changes, translation_key, interpolation_key => property_value)
        end

        def process_boolean_field_property(humanized_changes, field_data, property_key, true_translation, false_translation)
          property_value = field_data[property_key]&.last
          property_value = field_data[property_key.to_s]&.last if property_value.nil?
          return if property_value.nil?
          translation_key = property_value ? true_translation : false_translation
          add_message(humanized_changes, translation_key)
        end

        # Common configuration processing
        def process_configuration_field(humanized_changes, config, field_key, translation_key, interpolation_key = :value)
          field_value = config[field_key]
          return if field_value.blank?

          add_message(humanized_changes, translation_key, interpolation_key => field_value)
        end

        def process_configuration_array_field(humanized_changes, config, field_key, translation_key, interpolation_key = :value)
          field_changes = config[field_key]
          return unless field_changes.is_a?(Array) && field_changes.length == 2

          old_value = field_changes[0]
          new_value = field_changes[1]
          return if old_value == new_value

          add_bold_message(humanized_changes, translation_key,
            old_value: old_value, new_value: new_value)
        end

        # Get id from associations for a given property key
        # Automatically infers association type from property key (e.g., :journey_id -> :journey, :phase_id -> :phase)
        # @param property_key [Symbol, String] The property key to look up (e.g., :journey_id, :phase_id)
        # @return [Integer, nil] The id from the association, or nil if not found
        def get_id_from_associations(property_key)
          id_key = @entry.dig(:content, :properties, property_key)
          return if id_key.blank?

          # Infer association type from property key (e.g., journey_id -> journey, phase_id -> phase)
          association_type = property_key.to_s.sub(/_id$/, '').to_sym

          associations_data = @associations&.dig(association_type) || @associations&.dig(association_type.to_s)
          return if associations_data.blank?

          association_data = associations_data[id_key.to_s] || associations_data[id_key.to_s.to_sym] || associations_data[id_key]
          association_data&.dig(:id) || association_data&.dig('id')
        end

        # Convenience method for getting journey_id from associations
        # Handles both association key formats: :journey and :journey_id
        def get_journey_id_from_associations
          id_key = @entry.dig(:content, :properties, :journey_id)
          return if id_key.blank?

          associations_data = get_journey_associations_data
          return if associations_data.blank?

          association_data = get_association_data_by_key(associations_data, id_key)
          return if association_data.blank?

          extract_journey_id_from_association(association_data)
        end

        def get_journey_associations_data
          @associations&.dig(:journey) || @associations&.dig('journey') ||
            @associations&.dig(:journey_id) || @associations&.dig('journey_id')
        end

        def get_association_data_by_key(associations_data, id_key)
          associations_data[id_key.to_s] || associations_data[id_key.to_s.to_sym] || associations_data[id_key]
        end

        def extract_journey_id_from_association(association_data)
          association_data[:journey_id] || association_data['journey_id'] ||
            association_data[:id] || association_data['id']
        end

        # Convenience method for getting phase_id from associations
        def get_phase_id_from_associations
          associations_data = @associations&.with_indifferent_access&.dig(:phase)
          return if associations_data.blank?

          associations_data.values.first[:id]
        end
        # Check if hash has removed/added keys (Format 2 detection)
        def removed_added_keys?(hash)
          hash.key?(:removed) || hash.key?('removed') || hash.key?(TransformerConstants::CHANGE_KEYS_REMOVED)
        end

        # Get removed data from hash (handles multiple key formats)
        def get_removed_data(hash)
          hash[TransformerConstants::CHANGE_KEYS_REMOVED] || hash[:removed] || hash['removed']
        end

        # Get added data from hash (handles multiple key formats)
        def get_added_data(hash)
          hash[TransformerConstants::CHANGE_KEYS_ADDED] || hash[:added] || hash['added']
        end

        # Extract conditions from operators hash (Format 2: { "includes": [...] })
        def extract_conditions_from_operators(operator_data)
          return [] unless operator_data.is_a?(Hash)

          operator_data.each_with_object([]) do |(operator, conditions), result|
            next unless conditions.is_a?(Array)

            conditions.each do |condition|
              condition[:operator] ||= operator
              result << condition
            end
          end
        end

        # Group conditions by label for matching
        def group_conditions_by_label(conditions)
          conditions.group_by { |c| c[:label] || c[:field_label] }
        end

        # Collect all removed and added conditions from field_conditions (handles both Format 1 and Format 2)
        # Returns [all_removed, all_added]
        def collect_modified_conditions_from_field(field_conditions)
          all_removed = []
          all_added = []

          if removed_added_keys?(field_conditions)
            # Format 2: { "removed": { "includes": [...] }, "added": { "includes": [...] } }
            extract_conditions_from_field_level(field_conditions, all_removed, all_added)
          else
            # Format 1: { "includes": { "removed": [...], "added": [...] } } or { "includes": [...] }
            field_conditions.each do |operator, changes|
              if changes.is_a?(Hash)
                process_operator_changes_for_conditions(changes, operator, all_removed, all_added)
                collect_operator_array_conditions(changes, operator, all_removed, all_added)
              elsif changes.is_a?(Array)
                collect_operator_array_conditions(changes, operator, all_removed, all_added)
              end
            end
            collect_direct_added_conditions_at_operator_level(field_conditions, all_added)
          end

          [all_removed, all_added]
        end

        # Extract conditions from Format 2 structure (field level removed/added)
        def extract_conditions_from_field_level(field_conditions, all_removed, all_added)
          removed_data = get_removed_data(field_conditions)
          added_data = get_added_data(field_conditions)

          extract_conditions_from_operators_hash(removed_data, all_removed) if removed_data.present?
          extract_conditions_from_operators_hash(added_data, all_added) if added_data.present?
        end

        # Extract conditions from operators hash (Format 2: { "includes": [...] })
        def extract_conditions_from_operators_hash(operator_data, result_array)
          return unless operator_data.is_a?(Hash)

          operator_data.each do |operator, conditions|
            next unless conditions.is_a?(Array)

            conditions.each { |c| c[:operator] ||= operator }
            result_array.concat(conditions)
          end
        end

        # Process operator changes (Format 1: { "includes": { "removed": [...], "added": [...] } })
        def process_operator_changes_for_conditions(changes, operator, all_removed, all_added)
          return unless changes.is_a?(Hash)

          removed_conditions = get_removed_data(changes)
          added_conditions = get_added_data(changes)

          if removed_conditions.present?
            removed_conditions.each { |c| c[:operator] ||= operator }
            all_removed.concat(removed_conditions)
          end

          return if added_conditions.blank?
          added_conditions.each { |c| c[:operator] ||= operator }
          all_added.concat(added_conditions)
        end

        # Collect conditions from array format (Format 1: { "includes": [...] })
        def collect_operator_array_conditions(changes, operator, all_removed, all_added)
          return unless changes.is_a?(Array)

          changes.each { |c| c[:operator] ||= operator }
          all_added.concat(changes)
        end

        # Collect direct added conditions at operator level
        def collect_direct_added_conditions_at_operator_level(field_conditions, all_added)
          return unless field_conditions.key?(TransformerConstants::CHANGE_KEYS_ADDED) || field_conditions.key?(:added)

          added_conditions = get_added_data(field_conditions)
          return unless added_conditions.is_a?(Hash)

          added_conditions.each do |operator, conditions|
            next unless conditions.is_a?(Array)

            conditions.each { |c| c[:operator] ||= operator }
            all_added.concat(conditions)
          end
        end

        # Process matched conditions by label (for modified conditions)
        # This method collects conditions and returns them grouped, allowing each transformer to format messages as needed
        def process_matched_conditions_by_label(all_removed, all_added)
          removed_by_label = group_conditions_by_label(all_removed)
          added_by_label = group_conditions_by_label(all_added)
          common_labels = removed_by_label.keys & added_by_label.keys

          matched_pairs = []
          matched_removed = []
          matched_added = []

          common_labels.each do |label|
            removed_for_label = removed_by_label[label]
            added_for_label = added_by_label[label]
            min_count = [removed_for_label.length, added_for_label.length].min

            min_count.times do |i|
              matched_pairs << { removed: removed_for_label[i], added: added_for_label[i] }
              matched_removed << removed_for_label[i]
              matched_added << added_for_label[i]
            end
          end

          # Return matched pairs and remaining unmatched conditions (only exclude the ones that were actually matched)
          remaining_removed = all_removed - matched_removed
          remaining_added = all_added - matched_added

          { matched: matched_pairs, remaining_removed: remaining_removed, remaining_added: remaining_added }
        end
      end
    end
  end
end
