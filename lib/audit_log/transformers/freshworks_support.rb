# frozen_string_literal: true
module AuditLog
  module Transformers
    class FreshworksSupport < AuditLog::Transformers::ModuleTransformer
      FW_SUPPORT_CREATE_ATTRIBUTES = %i[
        active
        access_end_date
        account_wide_role_ids
        workspace_ids
        workspace_wide_role_ids
      ].freeze

      FW_SUPPORT_UPDATE_ATTRIBUTES = %i[
        active
        access_end_date
        role_configuration
      ].freeze

      def humanize_create(humanized_changes)
        FW_SUPPORT_CREATE_ATTRIBUTES.each do |attribute_name|
          next unless @properties.key?(attribute_name)
          attr_value = @properties[attribute_name]
          localized_name = translated_attribute_name(attribute_name)
          case attribute_name
            when :access_end_date
              humanized_changes.unshift(I18n.t('audit_log.freshworkssupport.description.granted', expiry_datetime: formatted_datetime(attr_value)))
            when :account_wide_role_ids
              humanized_changes << t('set_attribute_as_bold', { attribute_name: localized_name, attribute_val: get_role_names(attr_value) })
            when :workspace_ids
              humanized_changes << t('set_attribute_as_bold', { attribute_name: localized_name, attribute_val: get_workspace_names(attr_value) })
            when :workspace_wide_role_ids
              humanized_changes << t('set_attribute_as_bold', { attribute_name: localized_name, attribute_val: get_role_names(attr_value) })
          end
        end
        humanized_changes
      end

      def humanize_update(humanized_changes, changed_attributes)
        FW_SUPPORT_UPDATE_ATTRIBUTES.each do |attribute_name|
          next unless changed_attributes.key?(attribute_name)
          localized_name = translated_attribute_name(attribute_name)
          changed_value = changed_attributes[attribute_name]
          case attribute_name
            when :active
              key = changed_value[1] ? 'granted' : (system_user? ? 'expired' : 'revoked')
              expiry_datetime = formatted_datetime(@properties[:access_end_date])
              humanized_changes.unshift(I18n.t("audit_log.freshworkssupport.description.#{key}", expiry_datetime: expiry_datetime))
            when :access_end_date
              previous_val = formatted_datetime(changed_value[0])
              new_val = formatted_datetime(changed_value[1])
              humanized_changes << t('update', { field: localized_name, previous_val: previous_val, new_val: new_val })
            when :role_configuration
              humanized_changes << process_role_configuration_changes(changed_value)
          end
        end
        humanized_changes.flatten!
      end

      private

      def process_role_configuration_changes(role_config_changes)
        pre_role_config = role_config_changes[0]
        new_role_config = role_config_changes[1]
        action_changes = []
        return action_changes unless pre_role_config.is_a?(Hash) && new_role_config.is_a?(Hash)
        pre_role_config.each do |field_name, field_value|
          next if field_value == new_role_config[field_name]
          localized_name = translated_attribute_name(field_name)
          human_change = case field_name
            when :account_wide_role_ids
              t('update', { field: localized_name, previous_val: get_role_names(field_value), new_val: get_role_names(new_role_config[field_name]) })
            when :workspace_ids
              t('update', { field: localized_name, previous_val: get_workspace_names(field_value), new_val: get_workspace_names(new_role_config[field_name]) })
            when :workspace_wide_role_ids
              t('update', { field: localized_name, previous_val: get_role_names(field_value), new_val: get_role_names(new_role_config[field_name]) })
          end
          action_changes << human_change
        end
        action_changes
      end

      def translated_attribute_name(key, options = {})
        payload_type = @entry[:content][:type]
        translation_key = "audit_log.jolt_common.module.#{payload_type}.label.#{key}"
        I18n.t(translation_key, **options)
      end

      def object_name(properties = {})
        I18n.t('module_names.Agents')
      end

      def system_user?
        @actor[:id].to_i == ::Account.current.system_user_from_cache.id
      end

      def formatted_datetime(access_end_date)
        DateTime.parse(access_end_date).strftime("%d %b %Y at %I:%M %p") rescue I18n.t('audit_log.jolt_common.description.none')
      end
    end
  end
end
