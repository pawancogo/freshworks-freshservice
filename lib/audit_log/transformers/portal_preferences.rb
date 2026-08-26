# frozen_string_literal: true

module AuditLog
  module Transformers
    module PortalPreferences
      I18N_PREFERENCE_FIELDS = 'audit_log.portal.preference_fields'.freeze
      PREFERENCE_THEME_COLOR_KEYS = %w[tab_color modern_tab_color].freeze
      # Hypertrail may carry the full portal preferences hash; only these keys get humanized audit lines.
      AUDIT_DISPLAY_PREFERENCE_KEYS = %w[logo_link contact_info tab_color modern_tab_color].freeze

      private

      # +state_change+ is +[old_preferences_hash, new_preferences_hash]+ (Hypertrail flat JSON objects).
      def process_preferences_change(humanized_changes, state_change)
        old_prefs = coerce_to_indifferent_hash(state_change[0])
        new_prefs = coerce_to_indifferent_hash(state_change[1])
        changed_keys = (old_prefs.keys | new_prefs.keys).select { |k| old_prefs[k] != new_prefs[k] }
        return if changed_keys.blank?

        theme_keys = PREFERENCE_THEME_COLOR_KEYS
        theme_color_keys_changed = changed_keys & theme_keys
        if theme_color_keys_changed.size == 2
          old_hex = old_prefs['tab_color'] || old_prefs['modern_tab_color']
          new_hex = new_prefs['tab_color'] || new_prefs['modern_tab_color']
          old_name = get_theme_name_from_hex(old_hex)
          new_name = get_theme_name_from_hex(new_hex)
          humanized_changes << Array.wrap(t('theme_modified', previous_val: old_name, new_val: new_name)) if old_name != new_name
          changed_keys -= theme_keys
        end

        changed_keys.each do |key|
          next unless AUDIT_DISPLAY_PREFERENCE_KEYS.include?(key.to_s)

          field_name = portal_field_label_i18n_or_humanize(I18N_PREFERENCE_FIELDS, key)
          old_display = format_preference_value(old_prefs[key])
          new_display = format_preference_value(new_prefs[key])
          next if old_display == new_display

          humanized_changes << Array.wrap(t('update', {
            field: field_name,
            previous_val: old_display,
            new_val: new_display
          }))
        end
      end

      def get_theme_name_from_hex(hex)
        return TransformerConstants::NONE if hex.blank?
        theme = ::AccountConstants::SUPPORTED_DEW_COLORS.find { |t| t[:hex] == hex.strip }
        theme ? theme[:name] : hex
      end

      def format_preference_value(value)
        case value
        when nil then TransformerConstants::NONE
        when true then I18n.t("#{self.class::PORTAL_I18N_BOOLEAN}.affirmative")
        when false then I18n.t("#{self.class::PORTAL_I18N_BOOLEAN}.negative")
        else # "", " ", [], {}, etc.
          (value.respond_to?(:blank?) && value.blank?) ? TransformerConstants::NONE : value.to_s
        end
      end
    end
  end
end
