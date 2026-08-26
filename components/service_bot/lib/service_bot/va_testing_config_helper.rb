# frozen_string_literal: true

module ServiceBot
  module VaTestingConfigHelper
    # Core business logic methods that access instance variables directly

    def testing_mode_enabled?
      @config[:testing_mode]
    end

    def update_testing_mode
      @config[:testing_mode] = @params[:testing_mode] || false
    end

    def schedule_activation_reminder
      testing_config_service.set_activation_reminder
    end

    def update_enabled
      @config[:enabled] = @params[:enabled] || false
    end

    def testing_mode_disabled_in_params?
      @params.key?(:testing_mode) && @params[:testing_mode] == false
    end

    def testing_mode_being_activated?
      @params[:testing_mode] == true && !testing_mode_enabled?
    end

    def portal_toggle_activated?
      @params[:enabled] == true && !@config[:enabled]
    end

    def portal_toggle_deactivated?
      @params[:enabled] == false && @config[:enabled] == true
    end

    def first_time_user_setup?
      current_users.size == 1 && current_users.first == User.current&.id
    end

    def new_users
      users_from_params - current_users
    end

    def current_users
      initial_testing_group_data[:users] || []
    end

    def users_from_params
      @users_from_params ||= @params.dig(:testing_group, :users) || []
    end

    def notification_users
      (@testing_mode_being_activated || @portal_toggle_activated || first_time_user_setup?) ? all_users : new_users_list
    end

    def all_users
      @testing_group[:users] || []
    end

    def new_users_list
      return new_users if new_users.present?
      return @testing_group[:users].presence || [] if current_users.empty?
      []
    end

    def notify_users?
      new_users.present? || channel_updated?
    end

    def channel_updated?
      @testing_group[:channel_id] != initial_testing_group_data[:channel_id]
    end

    def initial_testing_group_data
      @config[:testing_group]&.dup || {}
    end

    def update_testing_group_in_config
      @testing_group[:users] = users_from_params.uniq if users_from_params.present?
      @config[:testing_group] = @testing_group
    end

    def disable_testing_mode
      testing_config_service.disable_testing_mode
      @config[:testing_mode] = false
      @config[:testing_group] = (@config[:testing_group] || {}).merge(end_date: Time.now.utc)
    end

    def testing_config_service
      @testing_config_service ||= ServiceBot::Services::TestingConfigService.new(
        params: {channel_type: @platform, workspace_id: @params[:workspace_id]}
      )
    end

    def send_notifications
      args = {
        users: notification_users,
        platform: @platform,
        channel_name: @testing_group[:channel_name]
      }.compact
      SidekiqWorker.enqueue(ServiceBot::VaTestingUserNotificationWorker, args)
    end

    def channel_id_empty?
      @testing_group[:channel_id].blank?
    end

    def channel_name_from_params
      @params.dig(:testing_group, :channel_name)
    end

    def update_channel_config
      return unless channel_id_empty? && channel_name_from_params
      @testing_group = testing_channel_manager.call
    end

    def update_users
      return if users_from_params.empty?
      @testing_group[:users] = users_from_params.uniq
      testing_config_service.set_users_to_cache(@testing_group[:users])
    end
  end
end
