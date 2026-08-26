# frozen_string_literal: true
module AuditLog
  module Transformers
    class Credential < AuditLog::Transformers::Base
      include Marketplace::ApiActions
      attr_accessor :humanized_changes

      SUPPORTED_ATTRIBUTES = {
        name: :name_changes,
        active: :active_changes,
        credential_type: :credential_type_changes,
        grant_type: :grant_type_changes,
        scope: :scope_changes,
        request_type: :request_type_changes,
        app_name: :app_name_changes
      }

      def initialize(entry, options = {})
        entry[:object][:ip_address] = entry.dig(:content, :properties, :ip_address)
        entry[:content][:properties] = entry[:object] || {}
        super(entry, options)
        @action = @entry[:action].gsub('credential_', '')
        @created_user_name = get_user_name(@entry.dig(:object, :created_by))
        @updated_user_name = get_user_name(@entry.dig(:object, :last_updated_by))
        @humanized_changes = []
      end

      def transform_description
        @credential = @entry[:content][:properties] || {}
        humanize_state_changes(@action.to_sym, @entry[:content][:changes])
      end

      private

      def translate(key, options = {})
        I18n.t("audit_log.credential.#{key}", **options)
      end

      def humanize_state_changes(action, changes)
        state_changes_text(action, changes)
        @humanized_changes.compact
      end

      def state_changes_text(action, changes)
        (changes || {}).each do |attribute, state_change|
          @humanized_changes << send(SUPPORTED_ATTRIBUTES[attribute], action, state_change) if SUPPORTED_ATTRIBUTES.key?(attribute)
        end
        return unless action == :destroy
        @humanized_changes << translate("#{action}.name", { name: @entry.dig(:content, :properties, :name) })
      end

      def name_changes(action, state_change)
        state_change[0].blank? ? translate('create.name', { name: state_change[1], user_name: @created_user_name }) : translate("#{action}.name", { old_name: state_change[0], new_name: state_change[1], user_name: @updated_user_name })
      end

      def active_changes(action, state_change)
        (state_change[1].eql?(1) || state_change[1].eql?(true)) ? translate('create.activated', { name: @entry.dig(:content, :properties, :name), user_name: @updated_user_name }) : translate("#{action}.deactivated", { name: @entry.dig(:content, :properties, :name), user_name: @updated_user_name })
      end

      def credential_type_changes(action, state_change)
        state_change[0].blank? ? translate('create.credential_type', { credential_type: Itil::CredentialsConstants::TYPES.dig(state_change[1]) }) : translate("#{action}.credential_type", { old_value: Itil::CredentialsConstants::TYPES.dig(state_change[0]), new_value: Itil::CredentialsConstants::TYPES.dig(state_change[1]) })
      end

      def grant_type_changes(action, state_change)
        if action.eql?(:create)
          translate('create.grant_type', { grant_type: I18n.t("js_translations.credentials.#{Itil::CredentialsConstants::GRANT_TYPE.dig(state_change[1])}") })
        elsif action.eql?(:update) && state_change[0] != state_change[1]
          old_value = state_change[0].nil? ? I18n.t("activities.none") : I18n.t("js_translations.credentials.#{Itil::CredentialsConstants::GRANT_TYPE.dig(state_change[0])}")
          new_value = state_change[1].nil? ? I18n.t("activities.none") : I18n.t("js_translations.credentials.#{Itil::CredentialsConstants::GRANT_TYPE.dig(state_change[1])}")
          translate("#{action}.grant_type", { old_value: old_value, new_value: new_value })
        end
      end

      def scope_changes(action, state_change)
        if action.eql?(:create)
          values = (state_change[1].presence || I18n.t("activities.none"))
          translate('create.scopes', { values: values })
        elsif action.eql?(:update) && state_change[0] != state_change[1]
          old_value = (state_change[0].presence || I18n.t("activities.none"))
          new_value = (state_change[1].presence || I18n.t("activities.none"))
          translate("#{action}.scopes", { old_value: old_value, new_value: new_value })
        end
      end

      def request_type_changes(action, state_change)
        if action.eql?(:create)
          translate('create.request_type', { request_type: I18n.t("js_translations.credentials.#{Itil::CredentialsConstants::REQUEST_TYPE.dig(state_change[1])}") })
        elsif action.eql?(:update) && state_change[0] != state_change[1]
          old_value = state_change[0].nil? ? I18n.t("activities.none") : I18n.t("js_translations.credentials.#{Itil::CredentialsConstants::REQUEST_TYPE.dig(state_change[0])}")
          new_value = state_change[1].nil? ? I18n.t("activities.none") : I18n.t("js_translations.credentials.#{Itil::CredentialsConstants::REQUEST_TYPE.dig(state_change[1])}")
          translate("#{action}.request_type", { old_value: old_value, new_value: new_value })
        end
      end

      def app_name_changes(action, state_change)
        if action.eql?(:create)
          translate_create_action(state_change)
        elsif action.eql?(:update) && state_change[0] != state_change[1]
          translate_update_action(state_change)
        end
      end

      def translate_create_action(state_change)
        app_name = formatted_app_name(state_change[1])
        translate('create.app_name', { name: app_display_name(app_name) })
      end

      def translate_update_action(state_change)
        old_value = formatted_app_name(state_change[0])
        new_value = formatted_app_name(state_change[1])
        translate('update.app_name', { old_value: app_display_name(old_value), new_value: app_display_name(new_value) })
      end

      def formatted_app_name(value)
        value.eql?(Itil::CredentialsConstants::APP_NAME_BLANK) ? I18n.t('activities.none') : value.presence || I18n.t('activities.none')
      end

      def app_display_name(internal_name)
        @app_display_name ||= {}
        @app_display_name[internal_name] ||= begin
          market_place_apps = load_orchestration_apps
          market_place_apps.dig(:installed_apps, internal_name, 'display_name') || market_place_apps.dig(:non_installed_apps, internal_name, 'locale', 'texts', 'display_name') || internal_name
        end
      end
    end
  end
end
