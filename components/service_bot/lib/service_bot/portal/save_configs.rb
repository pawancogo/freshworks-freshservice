# frozen_string_literal: true
module ServiceBot
  module Portal
    class SaveConfigs
      include ServiceBot::VaTestingConfigHelper

      def initialize(account:, portal:, freddy_configs:)
        @account = account
        @portal  = portal
        @freddy_configs = (freddy_configs || {}).with_indifferent_access
        @platform = 'support_portal'
        @testing_group = {}
      end

      def call
        return unless @account.va_controlled_rollout_permitted?
        should_set_default_va_testing_config? ? set_default_testing_config : merge_enabled_and_start_date
      end

      private

      def merge_enabled_and_start_date
        was_disabled = !@portal.va_testing_config[:enabled]
        enabling = @freddy_configs[:virtual_agent_portal]
        @portal.va_testing_config = @portal.va_testing_config.deep_merge(**(update_start_date || {}), enabled: @freddy_configs[:virtual_agent_portal] || false)
        @portal.save!
        return unless @portal.va_testing_config[:testing_mode]
        handle_notifications if enabling && was_disabled
        testing_config_service.cancel_activation_reminder unless @freddy_configs[:virtual_agent_portal]
      end

      def handle_notifications
        return if notification_users.empty?
        send_notifications
        testing_config_service.set_activation_reminder
      end

      def notification_users
        @portal.va_testing_config.dig(:testing_group, :users)
      end

      def update_start_date
        config = @portal.va_testing_config
        config.deep_merge(testing_group: { start_date: Time.now.utc, end_date: nil }) if @freddy_configs[:virtual_agent_portal] && config[:testing_mode]
      end

      def should_set_default_va_testing_config?
        @freddy_configs[:virtual_agent_portal] && va_testing_config_inactive?
      end

      def va_testing_config_inactive?
        @portal.va_testing_config.blank?
      end

      def set_default_testing_config
        @portal.va_testing_config = ServiceBot::DefaultVaTestingConfig.new(:support_portal, @portal.va_testing_config).call
        @portal.save!
        testing_config_service.set_users_to_cache([User.current&.id])
      end

      def testing_config_service
        @testing_config_service ||= ServiceBot::Services::TestingConfigService.new(params: { channel_type: 'support_portal' })
      end
    end
  end
end
