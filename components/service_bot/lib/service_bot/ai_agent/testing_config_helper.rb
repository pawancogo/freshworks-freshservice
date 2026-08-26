# frozen_string_literal: true

module ServiceBot
  module AiAgent
    module TestingConfigHelper
      def testing_mode_enabled?
        @mapping.testing_mode == true
      end

      def update_testing_mode
        @mapping.testing_mode = @params[:testing_mode] == true
      end

      def testing_mode_disabled_in_params?
        @params.key?(:testing_mode) && @params[:testing_mode] == false
      end

      def testing_mode_being_activated?
        @params[:testing_mode] == true && !testing_mode_enabled?
      end

      def first_time_activation?
        testing_mode_being_activated? || first_time_user_setup?
      end

      def first_time_user_setup?
        current_users.size == 1 && current_users.first == User.current&.id
      end

      def new_users
        users_from_params - current_users
      end

      def current_users
        testing_group_data[:users] || []
      end

      def users_from_params
        @users_from_params ||= Array(@params.dig(:testing_group, :users))
      end

      def notification_users
        @first_time_activation ? all_users : new_users_list
      end

      def all_users
        testing_group_data[:users] || []
      end

      def new_users_list
        return new_users if new_users.present?
        return all_users if current_users.empty?

        []
      end

      def notify_users?
        new_users.present?
      end

      def update_users
        return if users_from_params.empty?

        unique_users = users_from_params.uniq
        @mapping.testing_group = testing_group_data.merge(users: unique_users)
        testing_config_service.clear_cache
      end

      def channels_from_params
        @channels_from_params ||= Array(@params.dig(:testing_group, :channels))
      end

      def disable_testing_mode
        @mapping.testing_mode = false
        @mapping.testing_group = testing_group_data.merge(end_date: Time.current.utc)
      end

      def schedule_activation_reminder
        testing_config_service.set_activation_reminder
      end

      def testing_config_service
        @testing_config_service ||= ServiceBot::AiAgent::Services::TestingConfigService.new(
          channel_type: channel_type,
          channel_instance_id: @mapping.channel_instance_id,
          ai_agent_id: @ai_agent&.id
        )
      end

      def send_notifications
        return if notification_users.empty?

        enqueue_notification_worker
      end

      def update_start_date
        return unless testing_mode_being_activated?

        @mapping.testing_group = testing_group_data.merge(start_date: Time.current.utc, end_date: nil)
      end

      def set_deployed_info
        @mapping.deployed_at = Time.current
        @mapping.deployed_by = User.current&.id
      end

      private

      def testing_group_data
        @mapping.testing_group.presence || {}
      end

      def enqueue_notification_worker
        args = {
          users: notification_users,
          platform: channel_type,
          ai_agent_name: @ai_agent&.name
        }.compact
        SidekiqWorker.enqueue(ServiceBot::VaTestingUserNotificationWorker, args)
      end
    end
  end
end
