# frozen_string_literal: true
module Admin
  class SdSettingsBlueprint < ApplicationBlueprint
    view :basic do
      fields :id, :time_zone, :time_format
      field :ticket_display_id do |account|
        account.get_ticket_display_id
      end
    end

    view :sd_security_settings do
      field(:session_timeout_enabled) { |account| account.session_timeout_enabled? }
      field(:session_timeout_time) { |account| account.session_timeout }

      field(:authenticate_public_url) { |account| account.public_url_restricted? }
      field(:requester_share_tickets) { |account| account.features_included?(:requester_share_tickets) }
      field :ticket_sharing_public_url do |account|
        account.account_additional_settings_from_cache.ticket_sharing_configs[:ticket_sharing_public_url]
      end
      field :ticket_sharing_restricted_group_or_workspace do |account|
        account.account_additional_settings_from_cache.ticket_sharing_configs[:ticket_sharing_restricted_group_or_workspace]
      end
      field :ticket_sharing_for_requester_option do |account|
        account.account_additional_settings_from_cache.ticket_sharing_configs[:ticket_sharing_for_requester_option]
      end
      field(:whitelisted_attachment_extensions) { |account| account.whitelisted_attachment_extensions.join(',') }
      field(:whitelist_attachment_extensions) { |account| account.whitelisted_attachment_extensions? }
      field(:allow_empty_extension) { |account| account.allow_empty_extension? }
      field(:account_configuration_attributes) { |account| account.account_configuration.contact_info[:notification_emails] }
      field(:restricted_helpdesk) { |account| account.portal_config?(:restricted_helpdesk) ? 'create' : 'destroy' }
      field(:permissible_domains) { |account| account.permissible_domains }
    end

    view :sd_form_options do
      field(:time_zone_choices) { ActiveSupport::TimeZone.all.map { |zone| { label: zone.to_s, value: zone.name } } }
      field :list_of_users_for_admin_notification do |account|
        account.account_managers.map { |manager| { label: manager.name, value: manager.email } }
      end
    end

    view :sd_settings do
      include_view :basic
      include_view :sd_security_settings
      include_view :sd_form_options

      field :account_additional_settings_attributes do |account|
        additional_settings = account.account_additional_settings_from_cache
        attrs = {
          id: additional_settings.id,
          date_format: additional_settings.date_format,
          currency_symbol: additional_settings.currency_symbol,
          supported_languages: additional_settings.supported_languages,
          show_all_tickets: additional_settings.show_all_tickets
        }
        attrs
      end

      field :main_portal_attributes do |account|
        main_portal = account.main_portal_from_cache
        {
          id: main_portal.id,
          language: main_portal.language
        }
      end
    end
  end
end
