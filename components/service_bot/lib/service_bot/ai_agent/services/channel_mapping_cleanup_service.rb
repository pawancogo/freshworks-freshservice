# frozen_string_literal: true

module ServiceBot
  module AiAgent
    module Services
      class ChannelMappingCleanupService
        def initialize(channel_type:, channel_instance_id: nil)
          @account = Account.current
          @channel_type = channel_type
          @channel_instance_id = channel_instance_id
        end

        def call
          mappings = fetch_mappings
          return if mappings.empty?

          mappings.each do |mapping|
            clear_cache(mapping)
            disable_testing_config(mapping)
            mapping.destroy!
          rescue StandardError => e
            Rails.logger.error(
              "Failed to cleanup AiAgentChannelMapping on uninstall: " \
              "mapping_id=#{mapping.id} channel=#{@channel_type} " \
              "channel_instance_id=#{log_instance_id} error=#{e.class}: #{e.message}"
            )
          end

          Rails.logger.info(
            "AiAgentChannelMappings cleaned up on channel uninstall: " \
            "channel=#{@channel_type} channel_instance_id=#{log_instance_id} count=#{mappings.size}"
          )
        end

        private

        def fetch_mappings
          scope = @account.ai_agent_channel_mappings.by_channel(@channel_type)
          scope = scope.by_channel_instance(@channel_instance_id) if @channel_instance_id
          scope
        end

        def clear_cache(mapping)
          ::AiAgentChannelMapping.clear_active_agent_channel_instance_mapping_from_cache(@account.id, mapping.channel, mapping.channel_instance_id)
        rescue StandardError => e
          Rails.logger.error(
            "Failed to clear cache during channel uninstall cleanup: " \
            "mapping_id=#{mapping.id} channel=#{mapping.channel} " \
            "channel_instance_id=#{mapping.channel_instance_id} error=#{e.message}"
          )
        end

        def disable_testing_config(mapping)
          return unless mapping.testing_mode

          TestingConfigService.new(
            channel_type: mapping.channel,
            channel_instance_id: mapping.channel_instance_id,
            ai_agent_id: mapping.ai_agent_id
          ).cancel_activation_reminder
        rescue StandardError => e
          Rails.logger.error(
            "Failed to cancel activation reminder during channel uninstall cleanup: " \
            "mapping_id=#{mapping.id} channel=#{mapping.channel} " \
            "channel_instance_id=#{mapping.channel_instance_id} error=#{e.message}"
          )
        end

        def log_instance_id
          @channel_instance_id || 'all'
        end
      end
    end
  end
end
