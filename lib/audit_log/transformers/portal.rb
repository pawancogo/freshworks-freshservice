# frozen_string_literal: true
require_relative 'portal_login_conditions'
require_relative 'portal_ip_restriction'
require_relative 'portal_preferences'
require_relative 'portal_configs'

module AuditLog
  module Transformers
    class Portal < AuditLog::Transformers::ModuleTransformer
      include TransformerConstants
      include PortalLoginConditions
      include PortalIpRestriction
      include PortalPreferences
      include PortalConfigs

      PORTAL_I18N_ATTRIBUTES = 'audit_log.portal.attributes'.freeze
      PORTAL_I18N_LABELS = 'audit_log.portal.labels'.freeze
      PORTAL_I18N_BOOLEAN = 'audit_log.portal.boolean'.freeze
      PORTAL_I18N_WORKSPACE_MAPPING = 'audit_log.portal.workspace_mapping'.freeze
      PORTAL_ATTRIBUTES_SKIP_BASE_HUMANIZE = %w[
        preferences language workspace_display_ids login_config configs description
        whitelisted_ip_ranges whitelisted_ip_enabled whitelisted_ip_applies_to_agents logo fav_icon
      ].freeze

      def transform_description
        humanize_state_changes(@action, content_changes)
      end

      def content_changes
        (@entry.dig(:content, :changes) || {}).with_indifferent_access
      end

      def humanize_create(humanized_changes)
        super
        add_portal_name_on_create(humanized_changes)
        add_portal_url_on_create(humanized_changes)
        add_workspace_mapping_on_create(humanized_changes)
        add_ip_restriction_on_create(humanized_changes)
      end

      # +changes+ is always +content_changes+ (+HashWithIndifferentAccess+); symbol and string keys are equivalent.
      def humanize_update(humanized_changes, changes)
        super(humanized_changes, changes)
        # Process language changes separately to resolve to language name
        process_language_change(humanized_changes, changes[:language]) if changes[:language]
        # Process preferences hash changes - show which preference keys changed
        process_preferences_change(humanized_changes, changes[:preferences]) if changes[:preferences]
        # Process workspace mapping changes
        process_workspace_mapping_change(humanized_changes, changes[:workspace_display_ids]) if changes[:workspace_display_ids]
        # Process login_config changes (user mapping criteria)
        process_login_config_change(humanized_changes, changes[:login_config]) if changes[:login_config]
        # Process configs changes (portal features)
        process_configs_change(humanized_changes, changes[:configs]) if changes[:configs]
        # Process description changes to show actual values
        process_description_change(humanized_changes, changes[:description]) if changes[:description]
        # Process IP restriction changes
        process_ip_restriction_enabled_change(humanized_changes, changes)
        process_ip_restriction_applies_to_change(humanized_changes, changes)
        process_ip_restriction_change(humanized_changes, changes[:whitelisted_ip_ranges], changes) if changes[:whitelisted_ip_ranges]
        # Process logo and favicon (value-less, just "Modified")
        humanized_changes << Array.wrap(t('update_large_fields', { field: I18n.t("#{PORTAL_I18N_LABELS}.logo") })) if changes[:logo]
        return unless changes[:fav_icon]

        humanized_changes << Array.wrap(t('update_large_fields', { field: I18n.t("#{PORTAL_I18N_LABELS}.favicon") }))
      end

      private

      def coerce_to_indifferent_hash(value)
        (value || {}).with_indifferent_access
      end

      # Lookup +prefix.key+ under I18n; returns nil if missing (used by +attribute_translation+ and field-label helpers).
      def i18n_under_prefix_if_exists(prefix, key, **options)
        tk = "#{prefix}.#{key.to_s}"
        I18n.exists?(tk) ? I18n.t(tk, **options) : nil
      end

      # Shared by PortalPreferences and PortalLoginConditions. Fallback is +humanize+ only — unlike
      # +attribute_translation+, which falls through to +ModuleTransformer+ (+jolt_common.label+ / +parse_key+).
      def portal_field_label_i18n_or_humanize(namespaced_prefix, key)
        i18n_under_prefix_if_exists(namespaced_prefix, key) || key.to_s.humanize
      end

      def add_portal_name_on_create(humanized_changes)
        portal_name = content_changes.dig(:name, 1)
        return if portal_name.blank?
        humanized_changes << Array.wrap(t('set_attribute', {
          attribute_name: I18n.t("#{PORTAL_I18N_LABELS}.portal_name"),
          attribute_val: portal_name
        }))
      end

      def add_portal_url_on_create(humanized_changes)
        portal_url = content_changes.dig(:portal_url, 1)
        return if portal_url.blank?
        display_url = "https://#{portal_url.strip}"
        humanized_changes << Array.wrap(t('set_attribute', {
          attribute_name: I18n.t("#{PORTAL_I18N_LABELS}.portal_url"),
          attribute_val: display_url
        }))
      end

      def add_workspace_mapping_on_create(humanized_changes)
        workspace_ids = content_changes.dig(:workspace_display_ids, 1)
        return if workspace_ids.blank?
        mapping_display = format_workspace_mapping_display(workspace_ids)
        humanized_changes << Array.wrap(t('set_workspace_mapping', attribute_val: mapping_display))
      end

      def format_workspace_mapping_display(workspace_ids)
        return TransformerConstants::NONE if workspace_ids.blank?
        # Global workspace (display_id 1) = "All workspaces"
        return I18n.t("#{PORTAL_I18N_WORKSPACE_MAPPING}.all_workspaces") if workspace_ids == [::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID]
        workspace_names = get_workspace_names(workspace_ids)
        workspace_names.present? ? workspace_names.join(', ') : workspace_ids.join(', ')
      end

      def process_language_change(humanized_changes, state_change)
        humanized_changes << Array.wrap(t('update', {
          field: I18n.t("#{PORTAL_I18N_ATTRIBUTES}.language"),
          previous_val: get_language_name(state_change[0]),
          new_val: get_language_name(state_change[1])
        }))
      end

      # Audit sends a locale code string (e.g. +"en"+, +"zh-CN"+); +language+ change is +[old_code, new_code]+.
      # Login-condition payloads may vary casing; normalize via +Language::CASE_INSENSITIVE_MAP+.
      def get_language_name(language_code)
        return TransformerConstants::NONE if language_code.blank?
        code = language_code.strip
        language = Language.by_code(code)
        unless language
          canonical = Language::CASE_INSENSITIVE_MAP[code.downcase]
          language = Language.by_code(canonical) if canonical.present?
        end
        language ? language.name : code
      end

      def attribute_translation(key, options = {})
        i18n_under_prefix_if_exists(PORTAL_I18N_ATTRIBUTES, key, **options) || super
      end

      def process_workspace_mapping_change(humanized_changes, state_change)
        humanized_changes << Array.wrap(t('workspace_mapping_modified', {
          previous_val: format_workspace_mapping_display(state_change[0] || []),
          new_val: format_workspace_mapping_display(state_change[1] || [])
        }))
      end

      def get_workspace_names(workspace_ids)
        return [] if workspace_ids.blank?
        begin
          account_id = ::Account.current.id
          labels = ::Workspace.unscoped.where(account_id: account_id, display_id: workspace_ids).pluck(:display_id, :name).to_h
          workspace_ids.map { |id| labels[id].presence || id.to_s } # { 1 => "IT", 2 => "HR" } workspace can be deleted as well.
        rescue StandardError
          workspace_ids.map(&:to_s)
        end
      end

      def process_description_change(humanized_changes, state_change)
        humanized_changes << Array.wrap(t('update', {
          field: I18n.t("#{PORTAL_I18N_ATTRIBUTES}.description"),
          previous_val: format_description_value(state_change[0]),
          new_val: format_description_value(state_change[1])
        }))
      end

      def format_description_value(value)
        value.blank? ? TransformerConstants::NONE : value.strip[0..100]
      end

      def should_process?(attribute, state_change)
        return false if PORTAL_ATTRIBUTES_SKIP_BASE_HUMANIZE.include?(attribute.to_s)
        super
      end
    end
  end
end
