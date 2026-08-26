# frozen_string_literal: true
module ServiceBot
  module Slack
    class WorkspaceResource
      def initialize(workspace_id: nil, resource: nil)
        @workspace_id = workspace_id
        @resource = resource || Account.current.slack_app.integrated_resources.find_by(remote_integratable_id: workspace_id)
      end

      def self.all
        return [] unless slack_app
        resources(slack_app.integrated_resources)
      end

      def self.where(workspace_ids: [])
        return [] unless slack_app
        resources(slack_app.integrated_resources.where(remote_integratable_id: workspace_ids))
      end

      def configs=(config_data)
        self.config_data = config_data
      end

      def configs
        config_data
      end

      def notification_configs
        (config_data[:notifications] || {}).with_indifferent_access
      end

      def workspace_name
        config_data[:workspace_name]
      end

      def feature_configs
        ServiceBot::Slack::FeatureConfigs.new(params: {workspace_id: remote_integratable_id}).call
      end

      def upgrade_available
        ServiceBot::Slack::CurrentWorkspace.new(workspace_id: remote_integratable_id).upgrade_available?
      end

      def customize_url
        "https://slack.com/apps/#{SERVICE_BOT_CONFIG[:slack][:app_id]}?tab=settings"
      end

      def notification_supported?(options:, config_name:)
        return false if options[:group_notify]   # returning false since Platform handles slack group notifications
        notification_configs.dig(VIRTUAL_AGENT_CONFIG_MATRIX.dig(:service_bot_slack, :notifications, options[:type], config_name))
      end

      private

      def self.slack_app
        Account.current.slack_app
      end

      def method_missing(method, *args)
        return @resource.send(method, *args) if @resource.respond_to?(method)
        super
      end

      def self.resources(workspaces)
        (workspaces || []).map { |workspace| new(resource: workspace) }
      end
    end
  end
end
