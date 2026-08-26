# frozen_string_literal: true

module ServiceBot
  module Slack
    class CurrentWorkspace
      delegate :save!, :save, :configs=, to: :current_workspace

      def initialize(workspace_id: nil)
        @workspace_id = workspace_id
      end

      def remote_integratable_id
        current_workspace&.remote_integratable_id
      end

      def virtual_agent_enabled?
        configs.dig(:virtual_agent)
      end

      def channel_id
        inputs_config.dig(:channel_id)
      end

      def version
        workspace_version
      end

      def upgrade_available?
        workspace_version.to_i < ServiceBot.slack_install_version.to_i
      end

      def attachment_not_supported?
        workspace_version.to_i < ServiceBot::SLACK_ATTACHMENT_VERSION.to_i
      end

      def slack_app_gte?(version)
        workspace_version.to_i >= version.to_i
      end

      def inputs_config
        (configs.dig(:inputs) || configs).with_indifferent_access
      end

      def workspace_version
        inputs_config.dig(:version)
      end

      def configs
        return {} if current_workspace.blank?
        (current_workspace.configs || {}).with_indifferent_access
      end

      private

      def current_workspace
        @_current_workspace ||= @workspace_id ? workspace : slack_app
      end

      def slack_app
        Account.current.slack_app
      end

      def workspace
        ServiceBot::Slack::WorkspaceResource.new(workspace_id: @workspace_id)
      end
    end
  end
end
