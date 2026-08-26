module Sandbox
  class CreateSandboxWorker < BaseWorker
    include Sandbox::Constants
    include Sandbox::Utils
    include Sandbox::Helper::AccountHelper
    include Sandbox::Helper::DataHelper
    include Sandbox::Helper::EmailHelper
    include Sandbox::Helper::FileHelper
    include Sandbox::DataMigration

    sidekiq_options queue: :legacy_sandbox

    def perform args
      current_account = nil
      @sandbox_job = nil
      begin
        args.symbolize_keys!
        Rails.logger.info "CreateSandboxWorker ::: args ::: #{args.inspect}"
        current_account = Account.current
        current_user = current_account.users.find(args[:current_user_id]).make_current
        ActsAsTenant.current_tenant = current_account
        Account.current.enable_sandbox_v3!
        account_id = current_account.id
        Thread.current[:sandbox_creation] = true
        Thread.current[:sandbox_data_migration] = true
        return perform_sandbox_create_esm(args, current_account, current_user)
      rescue => e
        error_msg = "#{e}\nMessage - #{e.message}\nBacktrace -\n#{e.backtrace.join("\n")}"
        Rails.logger.error("Sandbox Exception  while data to file in account: #{account_id} \n#{error_msg}")
        send_error_notification(error_msg, I18n.t('sandbox.create_sandbox'), @sandbox_job.account_id)
        @sandbox_job.mark_as_error!(error_msg) if @sandbox_job
        @migrate_job.mark_as_error!(error_msg) if @migrate_job
        raise_ticket(SB_CREATE_ERROR_EMAIL, I18n.t('sandbox.create_sandbox_failure'), current_account, current_user.email)
        NewRelic::Agent.notice_error(e, {description: "Error creating sandbox account id - #{@sandbox_job.account_id}\nError Message - #{error_msg}"})
      ensure
        remove_directory(get_sb_path(account_id))
        Thread.current[:sandbox_data_migration] = nil
        ActsAsTenant.current_tenant = nil
        Thread.current[:synergy_signup] = nil
        Thread.current[:sandbox_pk_transform] = nil
        Thread.current[:sb_acc_available] = nil
        Thread.current[:sandbox_creation] = nil
        clear_import_mapper if Workspace.multi_workspace_mode?
      end

    end

    private

    def perform_sandbox_create_esm(args, prod_account, current_user)
      workspace = prod_account.workspaces.find_by(display_id: args[:ws_display_id]).make_current
      Rails.logger.info "Current Workspace #{workspace.inspect}"
      sandbox_account_id = create_sandbox_v2(args, prod_account, current_user)
      workspace.make_current
      prod_account.make_current
      perform_data_migration(sandbox_account_id, prod_account.id, current_user.email, args[:sb_acc_available])
      sync_data_for_analytics(sandbox_account_id)
      prod_account.make_current
      workspace.make_current
    end

    def create_sandbox_v2(args, prod_account, current_user)
      @sandbox_job = search_sandbox_job(prod_account.id, nil, SandboxJob::JOB_TYPES[:account_creation], SandboxJob::STATUSES[:in_progress], Workspace.current.display_id).last

      unless Rails.env.test? || Rails.env.staging?
        latest_expiry_date = prod_account.get_esm_final_expiry_date(context_tags: ['WorkspaceSandboxCreationWorker'])
        is_sandbox_creation_allowed = Sandbox::Helper::AccountHelper.legacy_sandbox_creation_allowed_for_datetime?(prod_account.id)

        if latest_expiry_date.blank? || (latest_expiry_date.utc <= DateTime.now.utc) || !is_sandbox_creation_allowed
          message = "message = Legacy sandbox creation blocked | latest_expiry_date = #{latest_expiry_date.inspect} "\
            "| is_sandbox_creation_allowed = #{is_sandbox_creation_allowed.inspect}"
          ::Utils::TaggedLogger.info(message, 'LegacySandboxExpiry', 'WorkspaceSandboxCreationWorker', 'Blocked', nrel: 1)
          raise(StandardError.new(message))
        end
      end

      sandbox_account_id = nil
      unless args[:sb_acc_available]
        dump_data(prod_account.id, args[:sb_acc_available])
        sandbox_account_id = perform_sb_creation(prod_account, current_user, args[:domain_name])
      else
        sandbox_account_id = prod_account.sandbox_account_id
        @sandbox_job.update({sandbox_account_id: sandbox_account_id})
        sandbox_account = fetch_sandbox_account(sandbox_account_id)
        if Workspace.current.display_id != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
          perform_single_workspace_destroy(sandbox_account_id, prod_account)
          @sb_acc_available = args[:sb_acc_available] if Workspace.multi_workspace_mode?
          dump_data(prod_account.id, args[:sb_acc_available])
          dump_ws_mapping_tables(prod_account.id)
        end
        associate_prod_with_sandbox(prod_account, sandbox_account)
      end
      sandbox_account_id
    end

    def dump_data(account_id, sb_acc_available)
      path = get_sb_path(account_id, Workspace.current.display_id)
      empty_directory(path)
      dump_data_to_file(account_id, sb_acc_available)
    end

    def perform_sb_creation(current_account, current_user, domain_name)
      workspace = Workspace.current
      sandbox_account = create_sandbox_account({prod_account: current_account, user: current_user, domain_name: domain_name})
      sandbox_account_id = sandbox_account.id
      workspace.make_current
      @sandbox_job.update_attribute(:sandbox_account_id, sandbox_account_id)
      associate_prod_with_sandbox(current_account, sandbox_account)
      post_account_creation_activities(sandbox_account, current_account)
      @sandbox_job.update_progress(CREATE_STATE[:account_create])
      sandbox_account_id
    end

    def perform_data_migration(sandbox_account_id, account_id, email, sb_acc_available = false)
      @migrate_job = create_sandbox_job(account_id, sandbox_account_id, SandboxJob::JOB_TYPES[:data_migration], Workspace.current.display_id)
      file_to_data_args = { account_id: sandbox_account_id, prod_account_id: account_id, current_user_email: email, sb_acc_available: sb_acc_available, workspace_id: Workspace.current.display_id, is_esm: true}
      file_to_data_args[:ws_available_in_sb] = check_ws_sandbox_available(sandbox_account_id, Workspace.current, Account.current) if sb_acc_available
      @pd_acc_id = Account.current.id
      populate_import_mapper(true) if sb_acc_available && Workspace.multi_workspace_mode? && Workspace.current.display_id != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      file_to_data(file_to_data_args)
      clear_import_mapper if sb_acc_available && Workspace.multi_workspace_mode? && Workspace.current.display_id != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      GlobalSidekiqWorker.enqueue(Workload::SandboxSyncWorker, { sync_acc_id: sandbox_account_id})
    end

    def check_ws_sandbox_available(sandbox_account_id, prod_workspace, prod_account)
      ws_sb_available = false
      Sharding.select_sandbox_shard do
        sandbox_account = Account.fetch_by_id(sandbox_account_id).make_current
        ws_sb_available = sandbox_account.workspaces_from_cache_by_display_ids.key?(prod_workspace.display_id)
      ensure
        prod_account.make_current
      end
      ws_sb_available
    end

    def associate_prod_with_sandbox(prod_account, sandbox_account)
      if Rails.env.test? || Rails.env.staging?
        expiry_date = DateTime.now + SANDBOX_EXPIRY_DAYS.days
      else
        latest_expiry_date = prod_account.get_esm_final_expiry_date(raise_exception: true, context_tags: ['WorkspaceSandboxCreationWorker'])
        creation_cutoff_date_string = Sandbox::Helper::AccountHelper.legacy_sandbox_creation_cutoff_date_utc(prod_account.id)
        creation_cutoff_date = DateTime.parse(creation_cutoff_date_string)

        if latest_expiry_date.utc <= creation_cutoff_date.utc
          expiry_date = creation_cutoff_date.in_time_zone(prod_account.time_zone)
        else
          expiry_date = latest_expiry_date
        end
        expiry_date -= 5.minutes # to avoid overlapping sandbox account destroy callback and workspace sandbox destroy callback
      end

      workspace_display_id = Workspace.current.display_id
      populate_sandbox_config(sandbox_account, workspace_display_id, expiry_date, :sandbox)
      Sharding.select_sandbox_shard do
        sandbox_account.make_current
        populate_sandbox_config(prod_account, workspace_display_id, expiry_date, :prod)
        Account.reset_current
      end
      prod_account.make_current
      args = {method: "enque_job".freeze, id: "#{prod_account.id}_#{workspace_display_id}", scheduled_time: expiry_date.iso8601, partition: KairosWrapper::LOW_RPM, webhook_params: {account_id: prod_account.id, sandbox_account_id: sandbox_account.id, workspace_id: workspace_display_id, to_invoke: 'sandbox_destroy'}}
      SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
      Sandbox::DestroyEmailNotification.new(prod_account, workspace_display_id).enqueue
    end

    def post_account_creation_activities(sandbox_account, prod_account)
      update_subscription(sandbox_account)
      cleanup_sandbox(sandbox_account)
    end

    def dump_ws_mapping_tables(account_id)
      Sharding.select_shard_of(account_id) do
        WS_MAPPING_MODELS.each do |model_class|
          create_files_for_batch(model_class, nil, nil, true)
        end
      end
    end

    def sync_data_for_analytics(sandbox_account_id)
      SB_ANALYTICS_SYNC_MODELS.each do |model_name|
        sync_params = { account_id: sandbox_account_id, model: model_name, pipeline: 'central', meta: 'analytics' }
        job_id = SidekiqWorker.enqueue(Central::SyncWorker, sync_params)
        Rails.logger.info("Enqueue application static data central push  for account: #{sandbox_account_id}, job_id: [#{job_id}], params: [#{sync_params}]")
      end
    end
  end
end
