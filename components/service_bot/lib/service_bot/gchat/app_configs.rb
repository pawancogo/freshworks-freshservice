# frozen_string_literal: true

module ServiceBot
  module Gchat
    class AppConfigs
      def initialize
        @account = Account.current
      end

      def call
        config_json.merge(installation_info)
      end

      private

      def config_json
        return {} if @account.gchat_app.blank?
        feature_configs_hash
      end

      def feature_configs_hash
        {
          upgrade_available: ServiceBot::Gchat::CurrentSpace.new.upgrade_available?,
          feature_configs: ServiceBot::Gchat::FeatureConfigs.new.call,
          customize_url: customization_url
        }
      end

      def installation_info
        {
          uninstall_in_progress: @account.channel_installation_disabled?(:service_bot_gchat),
          installed: @account.gchat_app.present?,
          virtual_agent_with_esm: @account.virtual_agent_with_esm?,
          ai_agent_deployed: ai_agent_deployed_on_gchat?
        }
      end

      def ai_agent_deployed_on_gchat?
        @account.chat_ai_agent_deployed_channels[:gchat]
      end

      def customization_url
        "https://chat.google.com/u/0/manage-bots?app=#{SERVICE_BOT_CONFIG[:gchat][:app_id]}"
      end
    end
  end
end
