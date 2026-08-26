# frozen_string_literal: true
module ServiceBot
  module Services
    class TestingConfigService
      SLACK = "slack"
      GCHAT = "gchat"
      MS_TEAMS = "ms_teams"
      SUPPORT_PORTAL = "support_portal"
      def initialize(params: {})
        @account = Account.current
        @channel_type = params[:channel_type].downcase
        @workspace_id = params[:workspace_id]
      end

      def testing_mode_enabled?
        case @channel_type
        when SLACK
          slack_testing_mode?
        when GCHAT
          gchat_testing_mode?
        when MS_TEAMS
          msteams_testing_mode?
        when SUPPORT_PORTAL
          support_portal_testing_mode?
        else
          false
        end
      end

      def user_in_testing_group?(user_id)
        BaseRedis.sismember?(users_list_key, user_id)
      end

      def channel_in_testing_group?(channel_id)
        BaseRedis.get_key(channel_key).to_s == channel_id.to_s
      end

      def set_users_to_cache(user_ids)
        remove_users_from_cache
        BaseRedis.sadd(users_list_key, user_ids)
      end

      def set_channel_to_cache(channel_id)
        BaseRedis.set_key(channel_key, channel_id)
      end

      def set_activation_reminder(reminder_count = 1)
        params = {
          account_id: @account.id,
          workspace_id: @workspace_id,
          reminder_count: reminder_count,
          to_invoke: "va_activation_reminder",
          platform: @channel_type
        }
        args = { method: "enque_job", id: remainder_id(reminder_count), scheduled_time: (Time.current + 15.days).iso8601, partition: KairosWrapper::LOW_RPM, webhook_params: params }
        SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
      end

      def disable_testing_mode
        clear_cache
        cancel_activation_reminder
      end

      def cancel_activation_reminder
        args = {
          method: "deque_job",
          id: cancellation_id,
          partition: KairosWrapper::LOW_RPM,
          webhook_params: { to_invoke: "va_activation_reminder" }
        }
        SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
      end

      private

      def va_org_wide_enablement_email
        args = { platform: @channel_type }
        SidekiqWorker.enqueue(ServiceBot::VaEnabledNotificationWorker, args)
      end

      def cancellation_id
        (@channel_type.to_s == 'support_portal')  ? "#{@channel_type}-*-#{@account.id}" : "#{@account.id}-*"
      end

      def remainder_id(reminder_count)
        (@channel_type.to_s == 'support_portal')  ? "#{@channel_type}-#{reminder_count}-#{@account.id}" : "#{@account.id}-#{reminder_count}"
      end

      def clear_cache
        remove_users_from_cache
        remove_channel_from_cache
      end

      def users_list_key
        Redis::RedisKeys::VA_TEST_USERS % { account_id: @account.id, platform: @channel_type, ws_name: workspace_name }
      end

      def channel_key
        Redis::RedisKeys::VA_TEST_CHANNEL % { account_id: @account.id, platform: @channel_type, ws_name: workspace_name }
      end

      def remove_users_from_cache
        BaseRedis.del(users_list_key)
      end

      def remove_channel_from_cache
        BaseRedis.del(channel_key)
      end

      def workspace_name
        case @channel_type
        when SLACK
          slack_app_configs.dig(:workspace_name)
        when GCHAT
          gchat_app_configs.dig(:space_name)
        when MS_TEAMS
          'default'
        end
      end

      def slack_testing_mode?
        slack_app_configs.dig(:testing_mode) && slack_app_configs['virtual_agent']
      end

      def gchat_testing_mode?
        gchat_app_configs.dig(:testing_mode) && gchat_app_configs['virtual_agent']
      end

      def support_portal_testing_mode?
        support_portal_configs[:enabled] && support_portal_configs[:testing_mode]
      end

      def msteams_testing_mode?
        msteams_app_configs.dig(:inputs, :testing_mode) && msteams_app_configs[:inputs]['ml_suggestions']
      end

      def slack_app_configs
        @slack_app_configs ||= ServiceBot::Slack::CurrentWorkspace.new(workspace_id: @workspace_id).configs
      end

      def gchat_app_configs
        @gchat_app_configs ||= ServiceBot::Gchat::CurrentSpace.new.configs
      end

      def msteams_app_configs
        @msteams_app_configs ||= ServiceBot::Msteams::CurrentTenant.new(tenant_id: @workspace_id).configs
      end

      def support_portal_configs
        @support_portal_configs ||= current_portal.va_testing_config
      end

      def current_portal
        @current_portal ||= (::Portal.current || Account.current.main_portal_from_cache)
      end
    end
  end
end
