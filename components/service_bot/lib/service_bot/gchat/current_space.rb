# frozen_string_literal: true

module ServiceBot
  module Gchat
    class CurrentSpace
      delegate :save!, :save, :configs=, to: :current_space

      def remote_integratable_id
        current_space&.remote_integratable_id
      end

      def virtual_agent_enabled?
        configs.dig(:virtual_agent)
      end

      def channel_id
        configs.dig(:channel_id)
      end

      def version
        configs.dig(:version)
      end

      def upgrade_available?
        version.to_i < ServiceBot.gchat_install_version.to_i
      end

      def attachment_not_supported?
        version.to_i < ServiceBot::GCHAT_ATTACHMENT_VERSION.to_i
      end

      def gchat_app_gte?(required_version)
        version.to_i >= required_version.to_i
      end

      def configs
        return {} if current_space.blank?
        (current_space.configs || {}).with_indifferent_access
      end

      private

      def current_space
        @_current_space ||= Account.current.gchat_app
      end
    end
  end
end
