# frozen_string_literal: true
module AuditLog
  module Transformers
    class EmailSettingsAndMailboxes < AuditLog::Transformers::ModuleTransformer
      DEFAULT_MAILBOX_CREATE_PROPERTIES_HASH = {
        name: :name,
        reply_email: :reply_email,
        to_email: :to_email,
        group_id: :group_id,
        department_id: :department_id,
        is_custom_mailbox: :is_custom_mailbox
      }.deep_freeze

      CUSTOM_MAILBOX_CREATE_PROPERTIES_HASH = {
        name: :name,
        reply_email: :reply_email,
        group_id: :group_id,
        department_id: :department_id,
        is_custom_mailbox: :is_custom_mailbox
      }.deep_freeze

      UPDATE_PROPERTIES_HASH = {
        name: :name,
        primary_role: :primary_role,
        reply_email: :reply_email,
        to_email: :to_email,
        group_id: :group_id,
        department_id: :department_id,
        is_custom_mailbox: :is_custom_mailbox
    }.deep_freeze

      def humanize_create(humanized_changes)
        humanized_changes << t('creation', { module_name: @module_name, name: @name })
        create_properties_hash = custom_mailbox? ? CUSTOM_MAILBOX_CREATE_PROPERTIES_HASH : DEFAULT_MAILBOX_CREATE_PROPERTIES_HASH
        create_properties_hash.each do |attribute_name, property_name|
          next unless process_attribute?(:create, attribute_name)
          translated_attribute_name = module_level_translation(attribute_name)
          change = case attribute_name
          when :group_id
            group_name = get_group_name(@properties[attribute_name])
            t('set_attribute', { attribute_name: translated_attribute_name, attribute_val: group_name })
          when :department_id
            department_name = get_department_name(@properties[attribute_name])
            t('set_attribute', { attribute_name: translated_attribute_name, attribute_val: department_name })
          when :is_custom_mailbox
            translated_attribute_name = custom_mailbox? ? module_level_translation('custom_mailbox') : module_level_translation('default_mailbox')
            t('set_attribute', { attribute_name: '', attribute_val: translated_attribute_name })
          else
            t('set_attribute', { attribute_name: translated_attribute_name, attribute_val: @properties[property_name] })
          end
          humanized_changes << change
        end
      end

      def humanize_update(humanized_changes, changed_attributes)
        UPDATE_PROPERTIES_HASH.each do |attribute_name, property_name|
          next unless changed_attributes.key?(property_name)
          next unless process_attribute?(:update, attribute_name)
          human_change = case attribute_name
            when :group_id
              process_group_changes(changed_attributes[:group_id])
            when :department_id
              process_department_changes(changed_attributes[:department_id])
            when :primary_role
              process_primary_role_changes(changed_attributes[:primary_role])
            when :is_custom_mailbox
              process_custom_mailbox_changes(changed_attributes[:is_custom_mailbox])
            else
              process_modified_attribute(attribute_name, changed_attributes[property_name])
          end
          humanized_changes << human_change
        end
        humanized_changes.unshift(t('updation', { module_name: @module_name, name: @name })) if humanized_changes.length > 1
      end

      private

      def process_custom_mailbox_changes(state_change)
        previous_value, new_value = :default_mailbox, :custom_mailbox
        if state_change[1] == false
          previous_value, new_value = :custom_mailbox, :default_mailbox
        end
        t('update', { field: module_level_translation('is_custom_mailbox'), previous_val: module_level_translation(previous_value), new_val: module_level_translation(new_value) })
      end

      def process_modified_attribute(attribute, state_change)
        previous_val = get_value_or_default(state_change[0])
        new_val = get_value_or_default(state_change[1])
        attribute_name = module_level_translation(attribute)
        t('update', {field: attribute_name, previous_val: previous_val, new_val: new_val })
      end

      def process_primary_role_changes(state_change)
        _old_state, new_state = state_change
        new_state ? module_level_translation('marked_primary') : module_level_translation('unmakred_primary')
      end

      def module_level_translation(key, options = {})
        payload_type = @entry[:content][:type]
        translation_key = "audit_log.jolt_common.module.#{payload_type}.label.#{key}"
        I18n.t(translation_key, **options)
      end

      def custom_mailbox?
        @properties[:is_custom_mailbox]
      end

      def process_attribute?(action, attribute_name)
        case attribute_name
          when :department_id
            ::Account.current.msp_account?
          when :to_email
            !custom_mailbox?
          else
            true
        end
      end

      def process_group_changes(group_changes)
        old_group_name, new_group_name = get_group_name(group_changes[0]), get_group_name(group_changes[1])
        t('update', { field: module_level_translation('group'), previous_val: old_group_name, new_val: new_group_name })
      end

      def process_department_changes(department_changes)
        old_department_name, new_department_name = get_department_name(department_changes[0]), get_department_name(department_changes[1])
        t('update', { field: module_level_translation('department_id'), previous_val: old_department_name, new_val: new_department_name })
      end
    end
  end
end
