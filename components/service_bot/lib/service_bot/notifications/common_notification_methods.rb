# frozen_string_literal: true

module ServiceBot
  module Notifications
    module CommonNotificationMethods
      include FreshserviceSdk::WorkspaceStrategies::ModuleConfig
      CHANNELS = [:msteams, :service_bot_slack, :service_bot_gchat].freeze

      # MS Teams Notification Config Vs Notification Template
      MS_TEAMS_TEMPLATE = {
        requester_ticket_resolved: :ticket_status_change,
        requester_ticket_reply_added: :ticket_note_requester,
        requester_service_request_approval: :collaborator_approval,
        requester_change_approval: :collaborator_approval,
        agent_updated: :ticket_agent_update,
        status_or_priority_changed: :ticket_property_update,
        note_added: :ticket_note_agent,
        reply_added: :ticket_note_agent,
        service_request: :collaborator_approval,
        agent_change_approval: :collaborator_approval,
        requester_ticket_survey: :ticket_survey,
        agent_ticket_survey: :ticket_survey
      }.freeze
      NOTE_CONFIG = [:ticket_reply, :ticket_note].freeze

      def model_changed?(key)
        @model_changes && @model_changes.key?(key)
      end

      def run_through_channels(config_name:, notify_to:, options:)
        CHANNELS.each do |channel|
          case channel
          when :msteams
            # handle single and multi tenancy notification scenarios for msteams
            handle_msteams_notification(config_name: config_name, notify_to: notify_to, options: options)
          when :service_bot_slack
            # handle single and multi tenancy notification scenarios for service_bot_slack
            handle_slack_notification(config_name: config_name, notify_to: notify_to, options: options)
          when :service_bot_gchat
            # handle notification scenarios for service_bot_gchat
            handle_gchat_notification(config_name: config_name, notify_to: notify_to, options: options)
          end
        end
      end

      def handle_msteams_notification(config_name:, notify_to:, options:)
        if WorkspaceStrategies::Helpers::ServiceBot.fetch(:multi_msteams_tenant?)
          multi_msteams_tenant_notifications(config_name: config_name, notify_to: notify_to, options: options)
        elsif notification_supported?(channel: :msteams, notify_to: notify_to, config_name: config_name, options: options)
          enqueue_job(channel: :msteams, job_input: job_params(config_name, notify_to), options: options)
        end
      end

      def handle_slack_notification(config_name:, notify_to:, options:)
        multi_slack_workspace_notifications(config_name: config_name, notify_to: notify_to, options: options)
      end

      def handle_gchat_notification(config_name:, notify_to:, options:)
        return unless notification_supported?(channel: :service_bot_gchat, notify_to: notify_to, config_name: config_name, options: options)

        enqueue_job(channel: :service_bot_gchat, job_input: job_params(config_name, notify_to), options: options)
      end

      def notification_supported?(channel:, config_name:, notify_to:, options:)
        VirtualAgentConfig.supported?(
          channel: channel,
          config_type: :notifications,
          user: notify_to,
          config_name: config_name,
          options: options )
      end

      def multi_slack_workspace_notifications(config_name:, notify_to:, options:)
        return if should_skip_notification?(notify_to)
        slack_workspace_id = fallback_workspace_id(notify_to)
        return if slack_workspace_id.nil?
        workspace = ServiceBot::Slack::WorkspaceResource.new(workspace_id: slack_workspace_id)
        return unless workspace.notification_supported?(options: options, config_name: config_name)
        enqueue_job(
          channel: :service_bot_slack,
          job_input: job_params(config_name, notify_to),
          options: options.merge(workspace_id: slack_workspace_id)
        )
      end

      def multi_msteams_tenant_notifications(config_name:, notify_to:, options:)
        return if notify_to.present? && should_skip_notification?(notify_to)
        tenant_id = ServiceBot::Msteams::TenantService.new(params: { user_email: notify_to&.email }).tenants.first&.remote_integratable_id
        return if tenant_id.nil?
        tenant = ServiceBot::Msteams::TenantResource.new(tenant_id: tenant_id)
        return unless tenant.notification_supported?(options: options, config_name: config_name)
        enqueue_job(
          channel: :msteams,
          job_input: job_params(config_name, notify_to),
          options: options.merge(workspace_id: tenant_id)
        )
      end

      def fallback_workspace_id(notify_to)
        ServiceBot::Slack::WorkspacesService.new(params: { user_email: notify_to&.email }).workspaces.first&.remote_integratable_id
      end

      def job_params(config_name, notify_to)
        {
          config_name: config_name,
          notify_to: notify_to,
          options: module_options(config_name, notify_to)
        }
      end

      def msteams_template(user_obj, config_name, options)
        template_key = msteams_template_key(user_obj, config_name, options)
        MS_TEAMS_TEMPLATE[template_key]
      end

      def user_type(user_obj)
        user_obj.agent? ? :agent : :requester
      end

      def user_notification_type(user_obj)
        user_obj.agent? ? :agent_notification : :requester_notification
      end

      def msteams_template_key(user_obj, config_name, options)
        # :nocov:
        options_dup = options.dup
        options_dup[:type] = :agent_notification if config_name.in?(NOTE_CONFIG) && user_obj.agent?
        VirtualAgentConfig::MSTeams.channel_config(config_name, user_type(user_obj), options_dup)
        # :nocov:
      end

      def enqueue_job(channel:, job_input:, options: )
        notify_ms_teams(job_input.merge(workspace_id: options[:workspace_id]), options) if channel.eql?(:msteams)
        notify_slack(job_input.merge(workspace_id: options[:workspace_id])) if channel.eql?(:service_bot_slack)
        notify_gchat(job_input.merge(workspace_id: options[:workspace_id])) if channel.eql?(:service_bot_gchat)
      end

      def notify_ms_teams(job_input, options)
        options[:group_notify] ? notify_ms_teams_group(job_input, options) : notify_ms_teams_dm(job_input, options)
      end

      def notify_slack(job_input)
        notify(job_input, :service_bot_slack)
      end

      def notify_gchat(job_input)
        notify(job_input, :service_bot_gchat)
      end

      def notify_ms_teams_dm(job_input, options)
        job_input[:options][:workspace_id] = job_input[:workspace_id] if job_input[:workspace_id].present?
        SidekiqWorker.enqueue(ServiceBot::NotificationsWorker, {
          notification_type: msteams_template(job_input[:notify_to], job_input[:config_name], options),
          object_id: id,
          options: job_input[:options]
        })
      end

      #  Since Hodorbot handles V1 msteams group notifications, FS will handle group notifications for version V2 & above.
      def notify_ms_teams_group(job_input, options)
        return unless ServiceBot::Msteams::CurrentTenant.new(tenant_id: job_input[:workspace_id]).msteams_v2_account?
        migrate_hodor_group_channels(job_input[:workspace_id])
        notify(job_input, :msteams)
      end

      def notify(job_input, channel_type)
        SidekiqWorker.enqueue(ServiceBot::ServiceBotNotificationsWorker, {
          config_name: job_input[:config_name],
          object_id: id,
          channel_type: channel_type,
          options: job_input[:options].merge!({
               doer_id: User.current.try(:id),
               model_changes: @model_changes,
               workspace_id: job_input[:workspace_id]
          })
        })
      end

      # Migrate hodor group channel to Freshservice if migration not done for the account
      def migrate_hodor_group_channels(tenant_id)
        return if hodor_group_channel_migrated?
        ServiceBot::Msteams::HodorGroupChannelDataMigrator.new({ account_ids: [Account.current.id], tenant_id: tenant_id }).call
      end

      def hodor_group_channel_migrated?
        BaseRedis.sismember?(Redis::RedisKeys::HODOR_GROUP_CHANNEL_MIGRATED_ACCOUNT_SET, Account.current.id)
      end

      private

      def mod
        :service_bot
      end

      def should_skip_notification?(notify_to)
        # TODO: Remove hardcoded Client::MSP_CLIENT_DISPLAY_ID during slack multitenancy support in MSP.
        # For single tenancy, we allow only if user is part of ws_id: 3.
        # For multi-tenancy, we allow only if the servicebot for slack is installed in user's workspace
        # by checking the workspace_context stored in integrated_resources table (config data column).
        strictly_local? && notify_to.tagged_workspace_id != Client::MSP_CLIENT_DISPLAY_ID
      end
    end
  end
end
