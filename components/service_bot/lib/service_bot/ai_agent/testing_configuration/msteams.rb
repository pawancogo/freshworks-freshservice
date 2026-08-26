# frozen_string_literal: true

module ServiceBot
  module AiAgent
    module TestingConfiguration
      class Msteams < BaseTestingConfiguration
        protected

        def channel_type
          'MS_TEAMS'
        end

        def update_testing_group
          update_channels
          super
        end

        def add_users_to_channel
          channel_id = testing_channel_id
          users = channel_users_to_add
          return if channel_id.blank? || users.empty?

          ServiceBot::Msteams::TestingUserManager.new(channel_id, users).call
        rescue StandardError => e
          Rails.logger.error("[AiAgentDeploy] Msteams#add_users_to_channel failed: #{e.message}")
        end

        private

        def update_channels
          channels = Array(@params.dig(:testing_group, :channels))
          return if channels.empty?

          @mapping.testing_group = testing_group_data.merge(channels: channels)
        end
      end
    end
  end
end
