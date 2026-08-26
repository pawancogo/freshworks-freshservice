# frozen_string_literal: true
require 'json'
module AuditLog
  module Transformers
    class ModuleTransformer < AuditLog::Transformers::Base
      ATTRIBUTE_NAME_MAPPING = {
        'description' => 'Description',
        'domains' => 'Domains'
      }

      def initialize(entry, options = {})
        super
        @payload_type = @entry.dig(:content, :type)
        @properties = @entry[:content][:properties] || {}
        @account_id = @entry[:account_id]
        @name = @properties[:name]
        @name = remove_prefix_suffix
        module_key = "js_translations.audit_logs.transformer.object_type.#{@entry[:content][:type]}"
        @module_name = I18n.exists?(module_key) ? I18n.t(module_key) : @entry[:content][:type]
        @associations = @entry[:content][:associations]
      end

      def transform_description
        humanize_state_changes(@action, @entry[:content][:changes] || {})
      end

      def remove_suffix_if_exists(name)
        suffix = @account_id
        if name.end_with?(suffix)
          name.sub(/#{suffix}\z/, '')
        else
          name
        end
      end

      def remove_prefix_suffix
        name = @name.to_s
        if name.start_with?('cf_')
          name = name.sub('cf_', '')
          name = name.gsub('_', ' ')
        end
        remove_suffix_if_exists(name)
      end

      def object_name(properties)
        @name
      end

      def t(key, options = {})
        I18n.t("audit_log.jolt_common.description.#{key}", **options)
      end

      def humanize_state_changes(action, changes)
        humanized_changes = []
        action = action.to_sym
        if action == TransformerConstants::ACTION_CREATE
          humanize_create(humanized_changes)
        elsif action == TransformerConstants::ACTION_UPDATE
          humanize_update(humanized_changes, changes)
        elsif action == TransformerConstants::ACTION_DESTROY
          humanize_destroy(humanized_changes)
        end
        humanized_changes
      end

      def get_value_or_default(value)
        if value.nil? || value == 'null'
          get_none_value
        elsif value.respond_to?(:empty?) && value.empty?
          get_none_value
        else
          value
        end
      end

      private

      def humanize_create(humanized_changes)
        humanized_changes << Array.wrap(t('creation', { module_name: @module_name, name: @name }))
      end

      def should_process?(attribute, state_change)
        attribute = attribute.downcase
        return false if attribute.end_with?('_id')
        return false if starts_with_any_key?(attribute)
        return false if contains_any_key?(attribute)
        clean_state_change(state_change)
        (state_change[0].nil? && state_change[1].nil?) ? false : true
      end

      def starts_with_any_key?(attribute)
        TransformerConstants::CHANGE_KEYS_STARTS_WITH.any? { |key| attribute.start_with?(key) }
      end

      def contains_any_key?(attribute)
        TransformerConstants::CHANGE_IGNORE_KEYS.any? { |key| attribute == key } ||
          TransformerConstants::CHANGE_KEYS_CONTAINS.any? { |key| attribute.include?(key) }
      end

      def clean_state_change(state_change)
        if state_change[0] != nil && state_change[0].instance_of?(String)
          state_change[0] = state_change[0].gsub("<p><br></p>", "")
          state_change[0] = nil if state_change[0].empty?
        end
        return unless state_change[1] != nil && state_change[1].instance_of?(String)
        state_change[1] = state_change[1].gsub("<p><br></p>", "")
        state_change[1] = nil if state_change[1].empty?
      end

      def humanize_update(humanized_changes, changes)
        humanized_changes.unshift( Array.wrap(t('updation', { module_name: @module_name, name: @name })) )
        (changes || {}).map do |attribute, state_change|
          attribute = attribute.to_s
          next if attribute == 'custom_fields'
          if attribute == 'filter_data'
            process_filter_data_change_for_update(humanized_changes, state_change)
            next
          end
          next unless should_process?(attribute, state_change)
          previous_val = get_value_or_default(state_change[0])
          new_val = get_value_or_default(state_change[1])
          attribute_name = (attribute == 'label') ? handle_label_attribute : attribute_translation(attribute, {})
          if attribute == 'description'
            humanized_changes << Array.wrap(t('update_large_fields', { field: attribute_name }))
          else
            humanized_changes << Array.wrap( t('update', {field: attribute_name, previous_val: previous_val, new_val: new_val }))
          end
        end
      end

      def humanize_destroy(humanized_changes)
        humanized_changes << Array.wrap(t('deletion', { module_name: @module_name, name: @name }))
      end

      def handle_label_attribute
        attribute_translation('label')
      end

      def parse_key(key)
        key.split('_').map(&:capitalize).join(' ')
      end

      def attribute_translation(key, options = {})
        translation_key = "audit_log.jolt_common.label.#{key}"
        I18n.exists?(translation_key) ? I18n.t(translation_key, **options) : parse_key(key)
      end

      def module_level_translation(key, options = {})
        payload_type = @entry[:content][:type]
        translation_key = "audit_log.jolt_common.module.#{payload_type}.label.#{key}"
        I18n.exists?(translation_key) ? I18n.t(translation_key, **options) : parse_key(key)
      end

      def helpdesk_access_type(access_type)
        Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TYPE[access_type]
      end

      def process_helpdesk_access_for_create(access_type, group_accesses)
        translated_access_label = I18n.t('ticket_templates.visibility.available_for')
        access_level = helpdesk_access_type(access_type)
        if access_level == :all
          [t('set_attribute_as', { attribute_name: translated_access_label, attribute_val: I18n.t('ticket_templates.visibility.all_agents') })]
        elsif access_level == :groups
          [
            [t('set_attribute_as', { attribute_name: translated_access_label, attribute_val: I18n.t('ticket_templates.visibility.groups') })],
            [I18n.t("audit_log.jolt_common.label.in_groups", group_names: get_group_names(group_accesses))]
          ]
        end
      end

      def process_filter_data_change_for_update(humanized_changes, state_change)
        # To be overridden by child transformers
      end
    end
  end
end
