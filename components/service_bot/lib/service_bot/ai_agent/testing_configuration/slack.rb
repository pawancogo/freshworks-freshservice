# frozen_string_literal: true

module ServiceBot
  module AiAgent
    module TestingConfiguration
      class Slack < BaseTestingConfiguration
        protected

        def channel_type
          'SLACK'
        end

        def update_testing_group
          update_channels
          super
        end

        def add_users_to_channel
          channel_id = testing_channel_id
          users = channel_users_to_add
          return if channel_id.blank? || users.empty?

          ServiceBot::Slack::TestingUserManager.new(
            channel_id, users, @mapping.channel_instance_id
          ).call
        rescue StandardError => e
          Rails.logger.error("[AiAgentDeploy] Slack#add_users_to_channel failed: #{e.message}")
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
