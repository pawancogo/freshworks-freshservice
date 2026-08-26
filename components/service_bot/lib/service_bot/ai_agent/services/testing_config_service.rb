# frozen_string_literal: true

module ServiceBot
  module AiAgent
    module Services
      class TestingConfigService
        def initialize(channel_type:, channel_instance_id:, ai_agent_id: nil)
          @account = Account.current
          @channel_type = channel_type.to_s
          @channel_instance_id = channel_instance_id.to_s
          @ai_agent_id = ai_agent_id
        end

        def testing_mode_enabled?
          return false unless active_agent_channel_instance_mapping_from_cache

          active_agent_channel_instance_mapping_from_cache.additional_settings[:testing_mode] == true
        end

        def user_in_testing_group?(user_id)
          return false unless testing_mode_enabled?

          users = active_agent_channel_instance_mapping_from_cache.additional_settings[:testing_group]&.dig(:users) || []
          Array(users).map(&:to_s).include?(user_id.to_s)
        end

        def channel_in_testing_group?(channel_id)
          return false unless testing_mode_enabled?

          channels = active_agent_channel_instance_mapping_from_cache.additional_settings.dig(:testing_group, :channels)
          return false if channels.blank?

          first_channel = channels.first
          stored_channel_id = first_channel&.dig('id')
          return false if stored_channel_id.nil?

          stored_channel_id.to_s == channel_id.to_s
        end

        def clear_cache
          ::AiAgentChannelMapping.clear_active_agent_channel_instance_mapping_from_cache(@account.id, @channel_type, @channel_instance_id)
        end

        def disable_testing_mode
          clear_cache
          cancel_activation_reminder
        end

        def set_activation_reminder(reminder_count = 1)
          params = {
            account_id: @account.id,
            channel_instance_id: @channel_instance_id,
            ai_agent_id: @ai_agent_id,
            reminder_count: reminder_count,
            to_invoke: 'ai_agent_activation_reminder',
            platform: @channel_type
          }
          args = {
            method: 'enque_job',
            id: reminder_id(reminder_count),
            scheduled_time: (Time.current + 15.days).iso8601,
            partition: KairosWrapper::LOW_RPM,
            webhook_params: params
          }
          SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
        end

        def cancel_activation_reminder
          args = {
            method: 'deque_job',
            id: cancellation_id,
            partition: KairosWrapper::LOW_RPM,
            webhook_params: { to_invoke: 'ai_agent_activation_reminder' }
          }
          SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
        end

        private

        def active_agent_channel_instance_mapping_from_cache
          ::AiAgentChannelMapping.active_agent_channel_instance_mapping_from_cache(@account.id, @channel_type, @channel_instance_id)
        end

        def reminder_id(reminder_count)
          "ai_agent-#{@channel_type}-#{@channel_instance_id}-#{reminder_count}-#{@account.id}"
        end

        def cancellation_id
          "ai_agent-#{@channel_type}-#{@channel_instance_id}-*-#{@account.id}"
        end
      end
    end
  end
end
