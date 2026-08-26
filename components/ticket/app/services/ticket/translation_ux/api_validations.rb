# frozen_string_literal: true

module Ticket
  module TranslationUx
    module ApiValidations
      extend self

      RENDER_INTERNAL_ERROR = 'render_500'
      USER_PREFS_KEY = :ticket_user_preferences
      TOGGLE_KEY = :reply_translation_toggle_disabled
      USER_PREFS_KEY_STR = USER_PREFS_KEY.to_s.freeze
      TOGGLE_KEY_STR = TOGGLE_KEY.to_s.freeze
      REPLY_TRANSLATION_BOOLEAN = ActiveModel::Type::Boolean.new
      METRIC_KEYS = %i[preview_clicked has_translation_error same_language_nudge_shown].freeze

      def render_translation_ux_service_result(controller, result)
        return controller.safe_send(:render_data, result.data, status: :ok) if result.ok
        return controller.safe_send(:render_errors, result.record.errors) if result.record
        return controller.safe_send(RENDER_INTERNAL_ERROR, result.exception) if result.exception

        error_opts = result.respond_to?(:error_options) ? (result.error_options || {}) : {}
        controller.safe_send(:render_request_error, result.error_key, result.http_status, error_opts)
      end

      def validate_translation_ux_edit(account:, user:, ticket:)
        return [:require_feature, 403, { feature: :ai_copilot_translation_ux_improvements }] unless
          account.ai_copilot_translation_ux_improvements?

        return [:access_denied, 403, {}] unless user.privilege?(:edit_ticket_properties, ticket)

        nil
      end

      def permit_user_preferences_params!(params)
        fields = ::Ticket::ApiTicketConstants::USER_PREFERENCES_TOGGLE_FIELDS
        params.permit(
          *ApiConstants::DEFAULT_PARAMS, :controller, :action, *fields,
          USER_PREFS_KEY => fields,
          ticket: [*fields, { USER_PREFS_KEY => fields }]
        )
      end

      def validate_user_preferences_params!(params, ticket: nil)
        permit_user_preferences_params!(params)
      rescue ActionController::UnpermittedParameters => e
        Rails.logger.error("[user_preferences] permit_fail backtrace #{Array(e.backtrace).first(12).join("\n")}")
        raise
      end

      def locale_allowed?(lang)
        Language::AVAILABLE_LOCALES_WITH_ID.key?(lang.to_s)
      end

      def extract_reply_translation_preferences(params, cname)
        preferences = find_toggle_value(params, cname)
        return {} unless preferences

        val = preferences[TOGGLE_KEY] || preferences[TOGGLE_KEY_STR]
        return {} if val.nil? || (val.is_a?(String) && val.strip.empty?)

        out = { TOGGLE_KEY => REPLY_TRANSLATION_BOOLEAN.cast(val) }
        METRIC_KEYS.each do |sym|
          sk = sym.to_s
          next unless preferences.key?(sym) || preferences.key?(sk)
          raw = preferences[sym] || preferences[sk]
          out[sym] = REPLY_TRANSLATION_BOOLEAN.cast(raw) unless raw.nil?
        end
        out
      end

      private

      def find_toggle_value(params, cname)
        bucket = params[cname] || params[cname.to_s]
        [
          params[USER_PREFS_KEY],
          params[USER_PREFS_KEY_STR],
          nested_prefs(bucket),
          params.dig(cname, USER_PREFS_KEY),
          params.dig(cname, USER_PREFS_KEY_STR),
          bucket,
          params
        ].compact.each do |h|
          next unless h.respond_to?(:key?)
          return h if h.key?(TOGGLE_KEY) || h.key?(TOGGLE_KEY_STR)
        end
        nil
      end

      def nested_prefs(bucket)
        return nil unless bucket.respond_to?(:key?)

        bucket[USER_PREFS_KEY] || bucket[USER_PREFS_KEY_STR]
      end
    end
  end
end
