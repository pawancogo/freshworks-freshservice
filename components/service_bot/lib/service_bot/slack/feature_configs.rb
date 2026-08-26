# frozen_string_literal: true
module ServiceBot
  module Slack
    class FeatureConfigs
      SLACK_FEATURES = %w[virtual_agent collaborate oncall_scheduling]

      def initialize(params: {})
        @account = Account.current
        @workspace_id = params[:workspace_id]
      end

      def call
        SLACK_FEATURES.map do |feature|
          {
            name: feature,
            configs: configs(feature)
          }
        end
      end

      private

      def configs(feature)
        case feature
        when "virtual_agent"
          virtual_agent_configs
        when "collaborate"
          slack_collaborate_configs
        end
      end

      def virtual_agent_configs
        current_workspace.configs.deep_merge(whitelisted_groups: whitelisted_groups_list, **advance_va_configs, **testing_group_data)
      end

      def slack_collaborate_configs
        { enabled: Config.collaboration.config.dig(:slack, :enabled) && collaboration_enabled? }
      end

      def collaboration_enabled?
        @workspace_id ? Config.collaboration.config.dig(:slack, :workspace_id).eql?(@workspace_id) : true
      end

      def whitelisted_groups_list
        @_whitelisted_groups_list ||= ServiceBot::Actions::WhitelistedGroups.new({ channel_type: "slack", workspace_id: @workspace_id}).groups
      end

      def current_workspace
        @_current_workspace ||= @workspace_id ? ServiceBot::Slack::WorkspaceResource.new(workspace_id: @workspace_id) : @account.slack_app
      end

      def advance_va_configs
        {
          legacy_va_customer: @account.mee_va_legacy_cx?,
          opt_for_advance_va: @account.va_summarize_enabled?
        }
      end

      def testing_group_data
        return {} if testing_group_users.blank?
        { testing_group: current_workspace.configs[:testing_group].merge(users: user_details) }
      end

      def testing_group_users
        @testing_group_users ||= current_workspace.configs.dig(:testing_group, :users)
      end

      def user_details
        @account.users.where(id: testing_group_users).map do |user|
          { id: user.id, name: user.name, email: user.email , is_agent: user.agent?, avatar_url: user.avatar_url }
        end
      end
    end
  end
end
