# frozen_string_literal: true

module ServiceBot::Helpers
  module UserHelper
    def self.clear_from_channel(user_email)
      configs = Account.current.installed_app_data(:msteams)&.configs
      SidekiqWorker.enqueue(ServiceBot::RegistrationWorker, {action: :clear_user, email_id: user_email, configs: configs}) if configs.present?
    end
  end
end
