# frozen_string_literal: true
module ServiceBot
  module Slack
    class AppConfigs

      def initialize
        @account = Account.current
      end

      def call
        config_json.merge(installation_info)
      end

      private

      def config_json
        return {} if @account.slack_app.blank?
        workspace_configs_json
      end

      def workspace_configs_json
        ServiceBot::Slack::WorkspaceBlueprint.render_as_json( ServiceBot::Slack::WorkspaceResource.all, { view: :app_configs, root: :workspaces })
      end

      def installation_info
        {
          uninstall_in_progress: @account.channel_installation_disabled?(:service_bot_slack),
          installed: @account.slack_app.present?,
          virtual_agent_with_esm: @account.virtual_agent_with_esm?,
          ai_agent_deployed: ai_agent_deployed_on_slack?
        }
      end

      def ai_agent_deployed_on_slack?
        @account.chat_ai_agent_deployed_channels[:slack]
      end

      def customization_url
        "https://slack.com/apps/#{SERVICE_BOT_CONFIG[:slack][:app_id]}?tab=settings"
      end
    end
  end
end
