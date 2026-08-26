# frozen_string_literal: true

module ServiceBot::Helpers
  module NotificationHelper
    def msteams_notification_configured?(notification_type)
      msteams_flag_configured?(notification_type) && app_config_data&.dig(:inputs, :channel_id) # If channel_id is not present, then skip sending notifications.
    end

    def msteams_flag_configured?(notification_type)
      app_config_data&.dig(:inputs, notification_type)
    end

    def app_config_data
      @_app_config_data ||= msteams_application&.configs&.deep_symbolize_keys
    end

    def msteams_application
      @_msteams_application ||= Account.current.installed_app_data(:msteams)
    end
  end
end
