# frozen_string_literal: true

module AuditLog
  module Transformers
    module PortalConfigs
      I18N_CONFIG_FIELDS = 'audit_log.portal.config_fields'.freeze
      I18N_FREDDY = 'audit_log.portal.freddy'.freeze
      I18N_STATE = 'audit_log.portal.state'.freeze
      I18N_FREDDY_ACCESS = 'audit_log.portal.freddy_access'.freeze
      I18N_AUDIENCE = 'audit_log.portal.audience'.freeze

      LOGGED_IN_OR_EVERYONE_CONFIGS = %w[anonymous_tickets open_solutions].freeze

      private

      def process_configs_change(humanized_changes, state_change)
        old_configs = coerce_to_indifferent_hash(state_change[0])
        new_configs = coerce_to_indifferent_hash(state_change[1])

        all_config_keys = (old_configs.keys + new_configs.keys).uniq

        all_config_keys.each do |key|
          key_str = key.to_s
          old_value = old_configs[key]
          new_value = new_configs[key]
          next if old_value == new_value

          if key_str == 'virtual_agent'
            process_virtual_agent_change(humanized_changes, old_value, new_value)
            next
          end

          field_name = portal_field_label_i18n_or_humanize(I18N_CONFIG_FIELDS, key_str)
          old_display = format_config_value(old_value, key_str)
          new_display = format_config_value(new_value, key_str)
          next if old_display == new_display

          humanized_changes << Array.wrap(t('update', {
            field: field_name,
            previous_val: old_display,
            new_val: new_display
          }))
        end
      end

      def process_virtual_agent_change(humanized_changes, old_va, new_va)
        old_va = coerce_to_indifferent_hash(old_va)
        new_va = coerce_to_indifferent_hash(new_va)
        old_empty = old_va[:enabled].nil?
        new_has_config = !new_va[:enabled].nil?
        return if old_empty && !new_has_config

        append_virtual_agent_enabled_change(humanized_changes, old_va, new_va)
        append_virtual_agent_testing_access_change(humanized_changes, old_va, new_va)
        append_virtual_agent_testing_users_change(humanized_changes, old_va, new_va)
      end

      def append_virtual_agent_enabled_change(humanized_changes, old_va, new_va)
        old_enabled = old_va[:enabled]
        new_enabled = new_va[:enabled]
        # nil / missing is the same effective state as false; avoid "disabled → disabled" when Hypertrail injects defaults.
        return if virtual_agent_enabled_equivalent_for_audit?(old_enabled, new_enabled)

        humanized_changes << Array.wrap(t('update', {
          field: portal_field_label_i18n_or_humanize(I18N_CONFIG_FIELDS, 'virtual_agent'),
          previous_val: format_freddy_enabled(old_enabled),
          new_val: format_freddy_enabled(new_enabled)
        }))
      end

      def virtual_agent_enabled_equivalent_for_audit?(old_val, new_val)
        old_off = old_val.nil? || old_val == false
        new_off = new_val.nil? || new_val == false
        return true if old_off && new_off

        old_val == new_val
      end

      def append_virtual_agent_testing_access_change(humanized_changes, old_va, new_va)
        old_testing = old_va[:testing_mode]
        new_testing = new_va[:testing_mode]
        old_access = format_freddy_access(old_testing)
        new_access = format_freddy_access(new_testing)
        return unless old_testing != new_testing && old_access != new_access

        humanized_changes << Array.wrap(t('update', {
          field: I18n.t("#{I18N_FREDDY}.who_can_access_field"),
          previous_val: old_access,
          new_val: new_access
        }))
      end

      def append_virtual_agent_testing_users_change(humanized_changes, old_va, new_va)
        old_group = coerce_to_indifferent_hash(old_va[:testing_group])
        new_group = coerce_to_indifferent_hash(new_va[:testing_group])
        old_user_ids = (old_group[:users] || []).sort
        new_user_ids = (new_group[:users] || []).sort
        return if old_user_ids == new_user_ids

        old_names = old_user_ids.present? ? get_user_names(old_user_ids) : TransformerConstants::NONE
        new_names = new_user_ids.present? ? get_user_names(new_user_ids) : TransformerConstants::NONE
        humanized_changes << Array.wrap(t('update', {
          field: I18n.t("#{I18N_FREDDY}.agent_testing_users_field"),
          previous_val: old_names,
          new_val: new_names
        }))
      end

      def format_freddy_enabled(enabled)
        I18n.t("#{I18N_STATE}.#{enabled ? 'enabled' : 'disabled'}")
      end

      def format_freddy_access(testing_mode)
        testing_mode ? I18n.t("#{I18N_FREDDY_ACCESS}.specific_users") : I18n.t("#{I18N_FREDDY_ACCESS}.all_users_with_portal")
      end

      def format_config_value(value, config_key = nil)
        return TransformerConstants::NONE if value.nil?
        return format_logged_in_or_everyone(value) if config_key && LOGGED_IN_OR_EVERYONE_CONFIGS.include?(config_key)
        return format_requester_group_ids(value) if config_key == 'change_request_group_ids'

        case value
        when true
          I18n.t("#{self.class::PORTAL_I18N_BOOLEAN}.affirmative")
        when false
          I18n.t("#{self.class::PORTAL_I18N_BOOLEAN}.negative")
        else
          value.to_s
        end
      end

      def format_requester_group_ids(ids)
        return TransformerConstants::NONE if ids.blank?
        names = get_requester_group_names(ids)
        names.present? ? names.join(', ') : ids.join(', ')
      end

      def get_requester_group_names(group_ids)
        begin
          account_id = ::Account.current.id
          labels = ::Itil::RequesterGroup.unscoped.where(account_id: account_id, id: group_ids).pluck(:id, :name).to_h
          group_ids.map { |id| labels[id.to_i].presence || id.to_s }
        rescue StandardError
          group_ids.map(&:to_s)
        end
      end

      def get_user_names(user_ids)
        return TransformerConstants::NONE if user_ids.blank?
        begin
          account_id = ::Account.current.id
          labels = ::User.where(account_id: account_id, id: user_ids).pluck(:id, :name).to_h
          user_ids.map { |id| labels[id.to_i].presence || id.to_s }.join(', ')
        rescue StandardError
          user_ids.map(&:to_s).join(', ')
        end
      end

      def format_logged_in_or_everyone(value)
        value ? I18n.t("#{I18N_AUDIENCE}.everyone") : I18n.t("#{I18N_AUDIENCE}.logged_in_users")
      end
    end
  end
end
