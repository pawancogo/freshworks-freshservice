class Fdadmin::ScheduledJobsController < Fdadmin::DevopsMainController
  include Itil::JobScheduleService

  before_action :verify_kairos_signature
  skip_before_action :verify_signature
  before_action :check_for_duplicate_schedule, if: :recurring_job?
  after_action :set_schedule_time, if: :recurring_job?
  before_action :load_and_validate_purge_config, only: [:purge_records]

  def destroy_feature_data
    GlobalSidekiqWorker.enqueue(DestroyFeatureData, {})
    head :ok
  end

  def ssl_status_poller
    SidekiqWorker.enqueue(FcmWorker, { account_id: params[:account_id], current_user_id: params[:current_user_id], portal_id: params[:id] }) unless params[:account_id].nil? || params[:id].nil? || params[:current_user_id].nil?
    head :ok
  end

  def rotate_d42_certificates
    GlobalSidekiqWorker.enqueue(Device42::RefreshMtlsCertificateWorker, {})
    head :ok
  end

  def task_remainders
    unless params[:account_id].nil? or params[:id].nil?
      account_id = params[:account_id]
      Sharding.select_shard_of(account_id) do
        newrelic_begin_rescue {
          account = Account.fetch_by_id(account_id).make_current
          task = account.itil_tasks.find(params[:id])
          check = account.subscription_from_cache.suspended? || (CommonConstants::ITIL_TASKABLE_TYPE.include?(task.taskable_type) && !account.features_included?(:itil_modules))
          Itil::Notifier.send_with_sidekiq(:task_reminder_mail, EmailNotification::TASK_REMINDER_MAIL, task) unless task.completed? || check || task.ola_paused?
        }
      end
    end
    head :ok
  end

  def journey_task_unassigned
    return if params[:account_id].nil? || params[:id].nil?
    account_id = params[:account_id]
    Sharding.select_shard_of(account_id) do
      Rails.logger.info("Journey task unassigned API params: #{params}")
      newrelic_begin_rescue do
        account = Account.fetch_by_id(account_id).make_current
        task = account.itil_tasks.find(params[:id])
        invalid = account.subscription_from_cache.suspended? || !task.journey_task? || !account.journeys_enabled? || task.owner_id.present? || task.completed?
        send_task_unassigned_notification(account, task) unless invalid
      end
    end
    head :ok
  end

  def journey_task_reminder
    return if params[:account_id].nil? || params[:id].nil?
    account_id = params[:account_id]
    Sharding.select_shard_of(account_id) do
      Rails.logger.info("Journey task reminder API params: #{params}")
      newrelic_begin_rescue do
        account = Account.fetch_by_id(account_id).make_current
        task = account.itil_tasks.find(params[:id])
        invalid = account.subscription_from_cache.suspended? || !task.journey_task? || !account.journeys_enabled? || task.completed?
        send_task_reminder_notification(account, task) unless invalid
      end
    end
    head :ok
  end

  def article_review_date_reminder
    ArticleReminder.new(params: params).call
    head :ok
  end

  def disable_freshworks_support_mode
    begin
      return if required_params_nil?(params)
      Sharding.select_shard_of(params[:account_id]) do
        Rails.logger.info "Disable freshworks support mode controller params : #{params}"
        account = Account.fetch_by_id(params[:account_id])
        return unless account
        account.make_current
        fw_support = account.freshworks_support
        if fw_support && fw_support.active?
          account.system_user_from_cache.make_current
          fw_support.update(active: false)
        end
      end
    rescue => e
      Rails.logger.info "Exception occurred while disabling freshworks support mode acc_id: #{params[:account_id]}, msg: #{e.message}, exp: #{e}"
    ensure
      Account.reset_current_account
      User.reset_current_user
    end
    head :ok
  end

  def freddy_copilot_license_usage_email
    GlobalSidekiqWorker.enqueue(Freddy::CopilotLicenseUsageReportSchedulerWorker, {})
    head :ok
  end

  def va_activation_reminder
    return if required_params_nil?(params)
    Sharding.select_shard_of(params[:account_id]) do
      Account.fetch_by_id(params[:account_id]).make_current
      ServiceBot::VaActivationReminder.new(params).call
    end
    head :ok
  end

  def ai_agent_activation_reminder
    return if required_params_nil?(params)
    Sharding.select_shard_of(params[:account_id]) do
      Account.fetch_by_id(params[:account_id]).make_current
      ServiceBot::AiAgent::ActivationReminder.new(params).call
    end
    head :ok
  end

  def purchase_order_overdue_notification
    unless params[:account_id].nil? or params[:id].nil?
      GlobalSidekiqWorker.enqueue(Workers::PurchaseOrderReminder, {account_id: params[:account_id], id: params[:id]})
    end
    head :ok
  end

  def probe_reports
    return if required_params_nil?(params)
    Sharding.select_shard_of(params[:account_id]) do
      Account.fetch_by_id(params[:account_id]).make_current
      SidekiqWorker.enqueue(Cmdb::ProbeScheduledReport, { probe_id: params[:id] } )
    end
    head :ok
  end

  def check_freshrelease_notifications
    GlobalSidekiqWorker.enqueue(FreshreleaseWorker, {action: 'poll_freshrelease_sqs'})
    head :ok
  end

  def multi_account_msp_digest
    GlobalSidekiqWorker.enqueue(MultiAccountMspDigest, {})
    head :ok
  end

  def purge_spam_and_deleted_tickets
    MigrationTemplates.process("job_for_all_shards", {klass: "PurgeSpamAndDeletedTickets", set_queue: :purge_spam_tickets, retry: 0, current_hour: Time.now.hour, raise_exception: true})
    head :ok
  end

  def archive_tickets
    GlobalSidekiqWorker.enqueue(Ticket::ArchiveTickets, {})
    head :ok
  end

  def purge_deleted_pcr
    MigrationTemplates.process("job_for_all_shards", {klass: "PurgeDeletedPcr", set_queue: :purge_pcr, retry: 0, current_hour: Time.current.hour, raise_exception: true})
    head :ok
  end

  def purge_records
    process_args = {
      klass: @purge_model_config[:worker_class] || 'PurgeRecordsWorker',
      model: @purge_model_key,
      model_config: @purge_model_config,
      set_queue: @purge_model_config[:sidekiq_queue].to_sym,
      retry: 0,
      raise_exception: true
    }
    process_args[:current_hour] = Time.current.hour if @purge_model_config.fetch(:filter_accounts_by_timezone, true)
    MigrationTemplates.process('job_for_all_shards', process_args)
    head :ok
  end

  def purge_deleted_workflows
    MigrationTemplates.process('job_for_all_shards', { klass: 'PurgeDeletedWorkflows', set_queue: :purge_deleted_workflows, retry: 0, raise_exception: true })
    head :ok
  end

  def clear_central_backup_queue
    GlobalSidekiqWorker.enqueue(ClearFreshPipe, {})
    head :ok
  end

  def clock_works
    safe_send(params[:to_invoke])
    head :ok
  end

  def delegate_deletion
    return if required_params_nil?(params)
    Sharding.select_shard_of(params[:account_id]) do
      Account.fetch_by_id(params[:account_id]).make_current
      SidekiqWorker.enqueue(DelegateDeletion, {account_id: params[:account_id], delegate_id: params[:id]})
    end
    head :ok
  end

  def post_to_yammer
    return if required_params_nil?(params)
    Sharding.select_shard_of(params[:account_id]) do
      Account.fetch_by_id(params[:account_id]).make_current
      SidekiqWorker.enqueue(Itil::Announcements::PostToYammer, {announcement_id: params[:id]})
    end
    head :ok
  end

  def clear_portal_cache
    return if required_params_nil?(params)
    Sharding.select_shard_of(params[:account_id]) do
      Account.fetch_by_id(params[:account_id]).make_current
      SidekiqWorker.enqueue(Itil::Announcements::ClearPortalCache, {account_id: params[:account_id]})
    end
    head :ok
  end

  def send_announcement_email
    return if required_params_nil?(params)
    Sharding.select_shard_of(params[:account_id]) do
      Account.fetch_by_id(params[:account_id]).make_current
      Itil::Announcement::ScheduledAnnouncementsHandler.new(params: {announcement_id: params[:id] }).call
    end
    head :ok
  end

  def delete_workspace
    return if required_params_nil?(params)
    Sharding.select_shard_of(params[:account_id]) do
      Account.fetch_by_id(params[:account_id]).make_current
      SidekiqWorker.enqueue(WorkspaceDeletion, { current_account_id: params[:account_id], workspace_id: params[:id], acts_as_tenant: true })
    end
    head :ok
  end

  # To delete freddy / system created PIR's in 3 days
  def delete_pir
    if params[:account_id].present? && params[:id].present?
      Sharding.select_shard_of(params[:account_id]) do
        Account.fetch_by_id(params[:account_id]).make_current
        return unless pir = Account.current.post_incident_reports.find_by(id: params[:id])
        return unless Account.current.system_user_from_cache.id == pir.updated_by
        SidekiqWorker.enqueue(Ticket::PostIncidentReport::DeleteWorker, { ticket_id: pir.ticket_id })
      end
    end
    head :ok
  end

  def itil_scheduler
    return if required_params_nil?(params)
    Sharding.select_shard_of(params[:account_id]) do
      Account.fetch_by_id(params[:account_id]).make_current
      SidekiqWorker.enqueue(PerformSchedule, {account_id: Account.current.id, schedule_id: params[:id]})
    end
    head :ok
  end

  def requested_items_es_update
    return if required_params_nil?(params)
    Sharding.select_shard_of(params[:account_id]) do
      Account.fetch_by_id(params[:account_id]).make_current
      SidekiqWorker.enqueue(RequestedItemEsUpdate, {item_id: params[:id]})
    end
    head :ok
  end

  def dst_transition_timescore_update
    tzs = params[:timezones].to_s
    GlobalSidekiqWorker.enqueue(AgentAvailability::TimeScoreUpdaterOnDstWorker, { timezones: tzs })
    head :ok
  end

  # Recurring (Feb 1 and Sep 1): reseed DST cohort on-off schedules.
  def dst_schedule_seed
    GlobalSidekiqWorker.enqueue(Dst::TransitionScheduleWorker, {})
    head :ok
  end

  def clear_account_data
    return  if params[:account_id].nil?
    GlobalSidekiqWorker.enqueue(ClearAccountData, { account_id: params[:account_id] })
  end

  def saas_sqs_poller
    GlobalSidekiqWorker.enqueue(Software::InitiateSaasPollers, {})
    head :ok
  end

  def saas_users_cleanup
     GlobalSidekiqWorker.enqueue(Software::MarkSaasAppUsersToStale, {})
     head :ok
  end

  def managed_assets_count_sync
    GlobalSidekiqWorker.enqueue(Cmdb::ManagedAssetsCountSync, {})
    head :ok
  end

  def cmdb_applications_sync
    GlobalSidekiqWorker.enqueue(Software::ApplicationsSyncToCentral, {})
    head :ok
  end

  def update_app_users_and_installations_usage
    modulo_value = schedule_count_to_update_software_usage - 1 # subtracting from 1 because modulo value should start from 0
    GlobalSidekiqWorker.enqueue(Software::UpdateAppUsersUsage, {account_modulo: modulo_value})
    # GlobalSidekiqWorker.enqueue(Software::UpdateAppInstallationsUsage, {account_modulo: modulo_value}) -  uncomment after discovery side changes for usage_data sync is done
    head :accepted
  end

  def clear_saas_addon_trial
    GlobalSidekiqWorker.enqueue(Software::ClearSaasAddonTrial, {})
    head :ok
  end

  def purge_old_helpdesk_activities
    MigrationTemplates.process("job_for_all_shards", {klass: "PurgeOldHelpdeskActivities", set_queue: :purge_old_activities, retry: 0, current_hour: Time.now.hour, raise_exception: true})
    head :ok
  end

  def cloud_discovery_sqs_poller
    GlobalSidekiqWorker.enqueue(Asset::CloudDiscovery::InitiateCloudDiscoveryPoller, {})
    head :ok
  end

  # Used for mkp freshorch - Tanium and Jumpcloud
  def cloud_sync_sqs_poller
    GlobalSidekiqWorker.enqueue(Workers::CloudSync::InitiatePoller, {})
    head :ok
  end

  def cab_reminder
    return if required_params_nil?(params)
    Sharding.select_shard_of(params[:account_id]) do
      Account.fetch_by_id(params[:account_id]).make_current
      SidekiqWorker.enqueue(Itil::CabAgendaWorker, {account_id: params[:account_id], window_id: params[:window_id], reminder_type: params[:reminder_type], reminder: params[:reminder]})
   end
    head :ok
  end

  def poll_sqs_dead_set_queue
    # Check Sidekiq current dead set count and enqueue worker to poll from sqs if dead set is less than 90%
    dead_jobs_count = Sidekiq::DeadSet.new.size.to_f
    # 5000 is the dead jobs limit we have for alerting, from freshops admin. If that value changes, change it here as well. Introducing this additional check
    # to ensure that within the threshold recurring dead jobs don't keep getting retried repeatedly and go back to dead, when dead set poller retries jobs.
    GlobalSidekiqWorker.enqueue(DeadSetPoller, {}) if dead_jobs_count > 5000 && (dead_jobs_count / Sidekiq::DeadSet.max_jobs.to_f * 100) < 90
    head :ok
  end

  def remove_forget_user_slow_queue
    GlobalSidekiqWorker.enqueue(RemoveForgetUserSlowQueue, {}) if BaseRedis.scard(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS).positive?
    head :ok
  end

  def check_forger_user_load
    GlobalSidekiqWorker.enqueue(CheckForgetUserLoad, {}) if BaseRedis.key_exists?(Redis::RedisKeys::FS_SUMO_DEPRECATION)
    head :ok
  end

  def schedule_sandbox_timeout
    GlobalSidekiqWorker.enqueue(InstanceManagement::MicroserviceCloneTimeoutWorker, {})
    head :ok
  end

  def scheduled_workflow_trigger
    return if params[:account_id].blank? || params[:workflow_id].blank?
    newrelic_begin_rescue do
      Sharding.select_shard_of(params[:account_id]) do
        acc = Account.fetch_by_id(params[:account_id]).make_current
        if !acc.subscription_from_cache.suspended?
          wf = Account.current.workflows.find_by(id: params[:workflow_id])
          throw 'scheduled_workflow_workflow_doesnot_exist' if wf.blank?
          worker_klass = schedule_executor_class(wf.module_id)
          SidekiqWorker.enqueue(worker_klass, { account_id: params[:account_id], workflow_id: params[:workflow_id], acts_as_tenant: true})
        end
      end
    end
    head :ok
  end

  def account_cancel
    return if required_params_nil?(params)
    Sharding.select_shard_of(params[:account_id]) do
      Billing::Service::SubscriptionService.schedule_cancellation
    end
    head :ok
  end

  def slack_reminder
    return if required_params_nil?(params)
    Sharding.select_shard_of(params[:account_id]) do
      Account.fetch_by_id(params[:account_id]).make_current
      SidekiqWorker.enqueue(Integrations::SlackReminderWorker, { account_id: params[:account_id], team_id: params[:remote_id]})
    end
    head :ok
  end

  def trial_subscription_expiry_reminder
    return if required_params_nil?(params)
    Sharding.select_shard_of(params[:account_id]) do
      Account.fetch_by_id(params[:account_id]).make_current
      SidekiqWorker.enqueue(ExplorePlan::NotificationWorker, { account_id: params[:account_id], action: params[:action_name], is_support: true})
    end
    head :ok
  end

  def delete_cloudflare_record
    domain_config = {domain_name: params[:domain_name], target_method: params[:target_method].to_sym}
    GlobalSidekiqWorker.enqueue(PodDnsUpdate, domain_config)
  end

  def destroy_cloned_instance
    return if params[:account_id].blank?
    GlobalSidekiqWorker.enqueue(InstanceManagement::ClonedDestroyWorker, { account_id: params[:account_id], target_instance_id: params[:target_instance_id] })
    head :ok
  end

  def sandbox_destroy
    return if required_params_nil?(params)
    destroy_args = {account_id: params[:account_id], sandbox_account_id: params[:sandbox_account_id]}
    Sharding.select_shard_of(params[:account_id]) do
      Account.fetch_by_id(params[:account_id]).make_current
      destroy_args.merge!({workspace_id: params[:workspace_id]})
    end
    if params[:schedule_cleanup]
      GlobalSidekiqWorker.enqueue(Sandbox::DestroyWorker, destroy_args)
    else
      Sharding.select_shard_of(params[:account_id]) do
        Account.fetch_by_id(params[:account_id]).make_current
        destroy_args.merge!({create_tag: params[:create_tag], current_user_email: params[:current_user_email], new_user_ids:  params[:new_user_ids]})
        destroy_args[:from_kairos] = true
        SidekiqWorker.enqueue(Sandbox::DestroyWorker, destroy_args)
      end
    end
    head :ok
  end

  def sandbox_destroy_notify
    return if params[:account_id].blank?

    Sharding.select_shard_of(params[:account_id]) do
      account = Account.fetch_by_id(params[:account_id]).make_current
      e_notif = Sandbox::DestroyEmailNotification.new(account, params[:workspace_id])
      e_notif.send_expiry_notification
      e_notif.enqueue
    end
    head :ok
  end

  def webhook_jobs_trigger
    GlobalSidekiqWorker.enqueue(WebhookJobsTrigger, {})
    head :ok
  end

  def initiate_explore_plan_sync
    GlobalSidekiqWorker.enqueue(ExplorePlan::ProcessSourceFileWorker, {})
    head :ok
  end

  def rollback_upgraded_trial_subscription
    return head :no_content if required_params_nil?(params)
    Sharding.select_shard_of(params[:account_id]) do
      Account.fetch_by_id(params[:account_id]).make_current
      SidekiqWorker.enqueue(ExplorePlan::RollbackUpgradedTrialSubscriptionWorker, { account_id: params[:account_id] })
    end
    head :ok
  end

  def forget_user
    return if required_params_nil?(params)
    opt = { user_id: params[:user_id] }
    if params[:agent].to_bool
      opt.merge!(options: {agent: true})
    end
    Sharding.select_shard_of(params[:account_id]) do
      Account.fetch_by_id(params[:account_id]).make_current
      SidekiqWorker.enqueue(ForgetUser, opt)
    end
    head :ok
  end

  def execute_timer_workflow
    return if required_params_nil?(params)
    Sharding.select_shard_of(params[:account_id]) do
      Account.fetch_by_id(params[:account_id]).make_current
      enqueue_scheduled_workflow(params) unless Account.current.subscription_from_cache.suspended?
   end
    head :ok
  end

  def execute_loop_workflow_callback
    return if required_params_nil?(params)
    Sharding.select_shard_of(params[:account_id]) do
      Account.fetch_by_id(params[:account_id]).make_current
      enqueue_workflow_loop_callback(params) unless Account.current.subscription_from_cache.suspended?
   end
    head :ok
  end

  def inactive_probe_report
    account_modulo = (Time.zone.now.utc.min / 10) % 4 if PodConfig['CURRENT_POD'].eql?('poduseast1')  # 4 batches of cron configured for US pod
    GlobalSidekiqWorker.enqueue(Cmdb::InactiveProbeSchedule, { account_modulo: account_modulo })
    head :ok
  end

  def msteams_oauth_v2_authorize_notification
    GlobalSidekiqWorker.enqueue(ServiceBot::Msteams::OauthV2MigrationNotificationWorker, {})
    head :ok
  end

  def purge_asset_candidates
    GlobalSidekiqWorker.enqueue(ProcessPurgeAssetCandidates, {})
  end

  def api_v1_deprecation_admin_notification
    GlobalSidekiqWorker.enqueue(ProcessApiV1DeprecationAdminNotification, {})
    head :ok
  end

  def rollback_subscription_trials
    return head :no_content if params[:account_id].nil? || params[:entity_id].nil?
    Sharding.admin_select_shard_of(params[:account_id]) do
      Account.fetch_by_id(params[:account_id]).make_current
      SidekiqWorker.enqueue(Trial::SubscriptionTrialExpiryWorker, { entity_id: params[:entity_id] })
    end
    head :ok
  end

  def api_v1_blocking_notification
    GlobalSidekiqWorker.enqueue(ProcessApiV1BlockingNotification, {current_hour: Time.zone.now.utc.hour.to_s})
    head :ok
  end

  def subscription_trials_notification
    return head :no_content if params[:account_id].nil? || params[:entity_id].nil?
    Sharding.admin_select_shard_of(params[:account_id]) do
      Account.fetch_by_id(params[:account_id]).make_current
      SidekiqWorker.enqueue(Trial::AddonNotificationWorker, { email_action: params[:email_action], entity_id: params[:entity_id]})
    end
    head :ok
  end

  def start_time_off_availability_update
    time_off_availability_update('start', params)
  end

  def end_time_off_availability_update
    time_off_availability_update('end', params)
  end

  def toggle_agent_availability
    agent_availability_update_enabled = MemoizeUntil.hour(:agent_availability_update) { BaseRedis.key_exists?(Redis::RedisKeys::AGENT_AVAILABILITY_UPDATE) }
    GlobalSidekiqWorker.enqueue(AgentAvailability::ShardJobsEnqueuer, {}) if agent_availability_update_enabled
    head :ok
  end

  private

    def load_and_validate_purge_config
      @purge_model_key = params[:model]
      return head :bad_request if @purge_model_key.blank?

      config = YAML.load_file(Rails.root.join('config/purge_records.yml')).with_indifferent_access
      @purge_model_config = config[:models][@purge_model_key]
      return head :not_found unless @purge_model_config
      return head :ok unless @purge_model_config[:enabled]
    end

    def recurring_job?
      @job_id, @sch_time = KairosConfig['jobs'][params[:to_invoke]]['job_id'], request.env['HTTP_SCHEDULED_TIME']
      @sch_time.present? && KAIROS_RECURRING_METHODS.include?(params[:to_invoke].to_sym)
    end

    def time_off_availability_update(type, params)
      return head :no_content if required_params_nil?(params)
      result = TimeOff::Services::TimeOffAvailabilityUpdateService.call(type: type, params: params)
      head result[:status]
    end

    def check_for_duplicate_schedule
      prev_sch_time = BaseRedis.get_key(@job_id)
      return unless prev_sch_time == @sch_time
      Rails.logger.info(Kairos::Errors::DUPLICATE_SCHEDULE % {job: @job_id, sch_time: prev_sch_time})
      head :ok
    end

    def set_schedule_time
      BaseRedis.set_key_and_expiry(@job_id, @sch_time, 5.minutes.to_i)
    end

    def enqueue_scheduled_workflow(params)
      wf_event_trigger_ids = JSON.parse(params[:wf_event_trigger_ids]) if params[:wf_event_trigger_ids].present?
      observer_doer_id = JSON.parse(params[:observer_doer_id]) if params[:observer_doer_id].present?
      wf_process_id = params[:wf_process_id] if params[:wf_process_id].present?
      event_params = params.merge({ acts_as_tenant: true, account_id: Account.current.id, portal_id: Portal.current&.id, wf_event_trigger_ids: wf_event_trigger_ids, observer_doer_id: observer_doer_id, wf_process_id: wf_process_id })
      LoadBalancedSidekiqWorker.enqueue(Workflow::ScheduleEventExecution, event_params)
    end

    def enqueue_workflow_loop_callback(params)
      wf_event_trigger_ids = JSON.parse(params[:wf_event_trigger_ids]) if params[:wf_event_trigger_ids].present?
      observer_doer_id = JSON.parse(params[:observer_doer_id]) if params[:observer_doer_id].present?
      wf_process_id = params[:wf_process_id] if params[:wf_process_id].present?
      event_params = params.to_h.merge({ acts_as_tenant: true, account_id: Account.current.id, portal_id: Portal.current&.id, wf_event_trigger_ids: wf_event_trigger_ids, observer_doer_id: observer_doer_id, wf_process_id: wf_process_id })
      LoadBalancedSidekiqWorker.enqueue(Workflow::Callback::Processor::Loop, event_params)
    end

    # reusing the same scheduler endpoint for ticket, problem, and change SLA Execution.
    # when paid worker for ticket is scheduled, it will schedule free worker for change and trial worker for problem
    # and similarly free worker for tickets and paid worker for change and trial worker for problem etc.,
    def paid_sla
      GlobalSidekiqWorker.enqueue(Admin::SlaScheduler, subscription_type: :paid)
      free_change_sla
      trial_problem_sla
    end

    def free_sla
      GlobalSidekiqWorker.enqueue(Admin::SlaScheduler, subscription_type: :free)
      trial_change_sla
      paid_problem_sla
    end

    def trial_sla
      GlobalSidekiqWorker.enqueue(Admin::SlaScheduler, subscription_type: :trial)
      paid_change_sla
      free_problem_sla
    end

    [:trial, :free, :paid].each do |subscription_type|
      [:problem, :change].each do |module_type|
        define_method("#{subscription_type}_#{module_type}_sla") do
          GlobalSidekiqWorker.enqueue(Admin::SlaScheduler, { subscription_type: subscription_type, module_type: module_type })
        end
      end
    end

    def paid_ola
      GlobalSidekiqWorker.enqueue(Admin::OlaScheduler, subscription_type: :paid)
    end

    def free_ola
      GlobalSidekiqWorker.enqueue(Admin::OlaScheduler, subscription_type: :free)
    end

    def trial_ola
      GlobalSidekiqWorker.enqueue(Admin::OlaScheduler, subscription_type: :trial)
    end

  # TODO: LegacyReport: Cleanup
  def archive_data_by_timezone
      # utc_time = Time.zone.now.utc
      # time_zones = Reports::Constants::TIMEZONES_BY_UTC_TIME[utc_time.hour.to_s]
      # yesterday_date_in_tz = utc_time.in_time_zone(time_zones[0]).to_date.yesterday
      # Resque.enqueue(Reports::Workers::ArchiveDataByTimeZone, {date: utc_time.strftime('%Y_%m_%d'), hour: utc_time.hour.to_s,
      #   :yesterday_date => yesterday_date_in_tz.to_s})
    end
  # TODO: LegacyReport: Cleanup

  # TODO: LegacyReport: Cleanup
  def load_archive_data_to_redshift
      # utc_time = Time.zone.now.utc
      # Resque.enqueue(Reports::Workers::LoadDataToRedshift, {date: utc_time.strftime('%Y_%m_%d'), hour: utc_time.hour.to_s})
    end

    # TODO: LegacyReport: Cleanup
    def load_regenerated_to_redshift
      # utc_time = Time.zone.now.utc
      # date, hour = utc_time.strftime('%Y_%m_%d'), utc_time.hour
      # if hour == 0
      #   datetime = 1.hour.ago.utc # we will load the data from folder which got created one hour ago
      #   date, hour = datetime.strftime('%Y_%m_%d'), datetime.hour
      # else
      #   hour = hour - 1
      # end
      # Resque.enqueue(Reports::Workers::LoadRegeneratedDataToRedshift, {date: date, hour: hour.to_s})
    end
    # TODO: LegacyReport: Cleanup

    # TODO: LegacyReport: Cleanup
    def run_redshift_table_vaccum
      # Resque.enqueue(Reports::Workers::RunRedshiftTableVacuum,{})
    end
    # TODO: LegacyReport: Cleanup

    def hardware_asset_expiry_notification_by_timezone
      utc_time = Time.zone.now.utc
      GlobalSidekiqWorker.enqueue(Asset::AssetNotificationByTimeZone, {date: utc_time.strftime('%Y_%m_%d'), hour: utc_time.hour.to_s,
                                  notification_type: Itil::EmailNotificationConstants::HARDWARE_ASSET_EXPIRY_NOTIFICATION
                                  })
    end

    def software_asset_expiry_notification_by_timezone
      utc_time = Time.zone.now.utc
      GlobalSidekiqWorker.enqueue(Asset::AssetNotificationByTimeZone, {date: utc_time.strftime('%Y_%m_%d'), hour: utc_time.hour.to_s,
                                  notification_type: Itil::EmailNotificationConstants::SOFTWARE_ASSET_EXPIRY_NOTIFICATION
                                  })
    end

    def perform_schedule_by_timezone
      GlobalSidekiqWorker.enqueue(PerformScheduleByTimeZone, {hour: Time.zone.now.utc.hour.to_s})
    end

    def purge_suspended_accounts
      GlobalSidekiqWorker.enqueue(PurgeSuspendedAccounts, {})
    end

    def plan_mismatch_accounts
      today = Time.zone.today
      last_saturday = today.end_of_month.downto(today.beginning_of_month).find(&:saturday?)
      GlobalSidekiqWorker.enqueue(ProcessPlanMismatchReport, {}) if today == last_saturday
    end

    def update_contract_status
      GlobalSidekiqWorker.enqueue(ContractStatusUpdaterTz, {hour: Time.zone.now.utc.hour.to_s})
    end

    def destroy_cmdb_data
      GlobalSidekiqWorker.enqueue(DestroyCmdb, {})
    end

    def fetch_yammer_posts
      GlobalSidekiqWorker.enqueue(Integrations::FetchYammerPosts, {})
    end

    def google_contact_sync
      GlobalSidekiqWorker.enqueue(Clockwork::GoogleContactSync,{})
    end

    def fetch_chrome_devices
      GlobalSidekiqWorker.enqueue(ChromeDeviceFetcher, {hour: Time.zone.now.utc.hour.to_s})
    end

    def find_announcements
      GlobalSidekiqWorker.enqueue(Itil::Announcements::FetchAnnouncements, {})
    end

    def paid_account_supervisor
      GlobalSidekiqWorker.enqueue(Admin::SupervisorScheduler, subscription_type: :paid)
    end

    def free_account_supervisor
      GlobalSidekiqWorker.enqueue(Admin::SupervisorScheduler, subscription_type: :free)
    end

    def trial_account_supervisor
      GlobalSidekiqWorker.enqueue(Admin::SupervisorScheduler, subscription_type: :trial)
    end

    def resque_failed_jobs_watcher
      GlobalSidekiqWorker.enqueue(Clockwork::JobsWatcher, { job_name: :resque_failed_jobs })
    end

    def resque_total_jobs_watcher
      GlobalSidekiqWorker.enqueue(Clockwork::JobsWatcher, { job_name: :resque_total_jobs })
    end

    def monitor_resque
      GlobalSidekiqWorker.enqueue(Clockwork::JobsWatcher, { job_name: :monitor_resque })
    end

    def clear_resque_jobs
      GlobalSidekiqWorker.enqueue(Clockwork::JobsWatcher, { job_name: :clear_resque_jobs })
    end

    # TODO: LegacyReport: Cleanup
    def upcoming_helpdesk_scheduled_tasks
      # Resque.enqueue(Workers::Clockwork::RakeTaskExecutor, { task: 'scheduled_task:trigger_upcoming', enqueued_at: Time.now.utc.to_s })
    end

    def dangling_helpdesk_scheduled_tasks
      # Resque.enqueue(Workers::Clockwork::RakeTaskExecutor, { task: 'scheduled_task:trigger_dangling', enqueued_at: Time.now.utc.to_s })
    end
    # TODO: LegacyReport: Cleanup
    def required_params_nil?(params)
      params[:account_id].nil? or params[:id].nil?
    end

    def schedule_count_to_update_software_usage
      current_time = Time.zone.now.utc
      first_schedule_hr = Software::ApplicationConstants::POD_TO_SCHEDULE_START_HR_IN_UTC[PodConfig['CURRENT_POD']]
      schedule_started_time = (current_time.hour < first_schedule_hr) ? (current_time.yesterday.beginning_of_day + first_schedule_hr.hours) : (current_time.beginning_of_day + first_schedule_hr.hours) # If remaining schedule running on next day, started time will be on previous day.
      ((current_time - schedule_started_time) / 60 / Software::ApplicationConstants::SCHEDULE_INTERVAL_IN_MINS_TO_UPDATE_USAGE_DATA).to_i + 1 # here schedule value starts from 0 so adding 1
    end

    def schedule_executor_class(module_id)
      case module_id
      when Workflow::WF_MODULES_LIST['ticket']
        return Workflow::Scheduled::TicketExecutor
      when Workflow::WF_MODULES_LIST['configitem']
        return Workflow::Scheduled::CmdbExecutor
      when Workflow::WF_MODULES_LIST['ittask']
        return Workflow::Scheduled::TaskExecutor
      when Workflow::WF_MODULES_LIST['problem'], Workflow::WF_MODULES_LIST['change'], Workflow::WF_MODULES_LIST['release']
        return Workflow::Scheduled::ItilExecutor
      when Workflow::WF_MODULES_LIST['applicationuser']
        return Workflow::Scheduled::SoftwareUserExecutor
      end
      throw 'scheduled_workflow_invalid_workflow_module'
    end

  def send_task_unassigned_notification(account, task)
    Itil::Notifier.send_with_sidekiq(:send_journey_notification, Itil::EmailNotificationConstants::JRN_TASK_UNASSIGNED, task, :journey_request_owner)
    email_notification = Itil::EmailNotification.find_by(notification_type: Itil::EmailNotificationConstants::JRN_TASK_UNASSIGNED)
    task.unassigned_notification
    next_scheduled_time = (Time.zone.now + email_notification.options['reminder'].to_i.hours).iso8601
    schedule_job({ id: task.id, account_id: account.id, to_invoke: 'journey_task_unassigned', scheduled_time: next_scheduled_time })
  end

  def send_task_reminder_notification(account, task)
    return unless task.schedule_next_journey_task_reminder?
    Itil::Notifier.send_with_sidekiq(:send_journey_notification, Itil::EmailNotificationConstants::JRN_TASK_REMINDER, task)
    email_notification = Itil::EmailNotification.find_by(notification_type: Itil::EmailNotificationConstants::JRN_TASK_REMINDER)
    task.reminder_notification

    next_scheduled_time = (Time.zone.now + email_notification.options['reminder'].to_i.hours).iso8601
    schedule_job({ id: task.id, account_id: account.id, to_invoke: 'journey_task_reminder', scheduled_time: next_scheduled_time })
  end
end
