# frozen_string_literal: true

module ServiceBot
  module Gchat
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
        workspace_version.to_i < ServiceBot.gchat_install_version.to_i
      end

      def attachment_not_supported?
        workspace_version.to_i < ServiceBot::GCHAT_ATTACHMENT_VERSION.to_i
      end

      def gchat_app_gte?(version)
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
        @_current_workspace ||= gchat_app
      end

      def gchat_app
        Account.current.gchat_app
      end
    end
  end
end
