# frozen_string_literal: true

module ServiceBot
  module VaTestingConfiguration
    class Portal
      include ServiceBot::VaTestingConfigHelper

      def initialize(platform, config, params = {})
        @platform = platform.to_s
        @config = config.with_indifferent_access || DefaultVaTestingConfig::DEFAULT_CONFIG
        @params = params || {}
        @testing_group = initial_testing_group_data
        @portal = @params[:portal]
        @testing_mode_being_activated = testing_mode_being_activated?
        @portal_toggle_activated = portal_toggle_activated?
        @portal_toggle_deactivated = portal_toggle_deactivated?
      end

      def call
        update_start_date
        update_enabled
        if testing_mode_disabled_in_params?
          disable_testing_mode
          return @config
        end
        testing_config_service.cancel_activation_reminder if @portal_toggle_deactivated
        schedule_activation_reminder if first_time_activation? && !@portal_toggle_deactivated
        update_testing_mode
        update_testing_group
        @config
      end

      def update_testing_group
        return unless testing_mode_enabled? || first_time_activation?
        update_users
        send_notifications if send_notification? && !@portal_toggle_deactivated
        update_testing_group_in_config
      end

      def update_start_date
        @testing_group = (@testing_group || {}).merge(start_date: Time.now.utc, end_date: nil) if update_start_date?
      end

      def update_start_date?
        @testing_mode_being_activated || @portal_toggle_activated
      end

      private

      def first_time_activation?
        @testing_mode_being_activated || @portal_toggle_activated || first_time_user_setup?
      end

      def send_notification?
        notify_users? || first_time_activation?
      end
    end
  end
end
