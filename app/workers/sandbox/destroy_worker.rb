module Sandbox
  class DestroyWorker < BaseWorker
    include Sandbox::Helper::AccountHelper
    include Sandbox::HelperMethods
    include Sandbox::Helper::DestroyHelper
    include FreshdeskCore::Model
    include Account::PayloadHelper
    include Sandbox::ActivationMigration

    sidekiq_options :queue => :sandbox

    def perform args
      _destroy_failed = false
      return sb_destroy_esm(args)
    end

    def sb_destroy_esm(args)
      begin
        Thread.current[:destroy_sandbox] = true
        current_account = Account.current
        current_account.users.find_by(email: args[:current_user_email]).try(:make_current) if args[:current_user_email]
        Rails.logger.info "Destroy Sandbox has been initiated for account_id=#{current_account.id}, args: #{args.inspect}"
        workspace = current_account.workspaces.find_by(display_id: args[:workspace_id]).make_current
        @workspace_name = workspace.name if workspace.present?
        sandbox_account_id = current_account.sandbox_account_id
        sandbox_config = ::Config.sandbox_config
        Rails.logger.info "Config value in sb_destroy_esm #{sandbox_config.inspect}"
        sandbox_account_id ||= sandbox_config.config.dig(:sandbox, :id)
        single_workspace_destroy = args.key?(:single_workspace_destroy) ? args[:single_workspace_destroy] : any_other_active_sandbox_available?(current_account, sandbox_account_id)
        Rails.logger.info "Skipping Sandbox Destroy for account_id=#{current_account.id}, scheduled_sandbox_id=#{args[:sandbox_account_id]}" and return if sandbox_account_id != args[:sandbox_account_id].to_i
        if args[:from_kairos]
          workspace_display_id = args[:workspace_id]
          expiry_datetime = sandbox_expiry_date(sandbox_config, workspace_display_id.to_i)
          current_datetime = Time.zone.now.utc
          if expiry_datetime.nil? || expiry_datetime > current_datetime
            Rails.logger.info "Skipping Sandbox Destroy for account_id=#{current_account.id}, scheduled_sandbox_id=#{args[:sandbox_account_id]}, expiration_date: #{expiry_datetime}"
            unless expiry_datetime.nil?
              args = { method: "enque_job".freeze, id: "#{current_account.id}_#{workspace_display_id}", scheduled_time: expiry_datetime.iso8601, partition: KairosWrapper::LOW_RPM, webhook_params: { account_id: current_account.id, sandbox_account_id: sandbox_account_id, workspace_id: workspace_display_id, to_invoke: 'sandbox_destroy' } }
              SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
              Sandbox::DestroyEmailNotification.new(current_account, workspace_display_id).enqueue
            end
            return
          end
        end
        Rails.logger.info "after validation #{single_workspace_destroy}"
        sandbox_job = search_sandbox_job(current_account.id, sandbox_account_id, SandboxJob::JOB_TYPES[:destroy_sandbox], SandboxJob::STATUSES[:in_progress], workspace.display_id).last
        deque_from_kairos(current_account.id, sandbox_account_id)
        _destroy_failed = false
        sandbox_account_domain, sandbox_freshid_account_id = perform_sb_destroy(sandbox_account_id, workspace, single_workspace_destroy)
        sandbox_job&.mark_as_completed!
        current_account.make_current
        ActsAsTenant.current_tenant = current_account
        post_destroy_activities(args, current_account, sandbox_account_id, single_workspace_destroy, sandbox_account_domain, sandbox_freshid_account_id)
        Rails.logger.info "Sandbox has been destroyed successfully for account_id=#{current_account.id}"
      rescue => e
        _destroy_failed = true
        error_msg = "#{e}\n Sandbox destroy failed Message - #{e.message}\nBacktrace -\n#{e.backtrace.join("\n")}"
        raise_destroy_error(error_msg, current_account, sandbox_account_id, args, sandbox_job)
        NewRelic::Agent.notice_error(e, {description: "Error while destroying sandbox account for production id - #{current_account.id}\nError Message - #{error_msg}"})
      ensure
        ActsAsTenant.current_tenant = current_account
        current_account.make_current
        unless _destroy_failed
          sandbox_job.destroy if sandbox_job.present?
          ::Config.clear_cache_for(:sandbox_config)
        end
        Thread.current[:destroy_sandbox] = nil
      end
    end

    # rubocop:disable Rails/DynamicFindBy
    def ensure_org_acc_mapping_cache_removal
      org_domain = Account.current.organisation_domain
      sandbox_account_domain = Account.current.full_domain&.gsub(Account.current.domain, "#{Account.current.domain}-fs-sandbox")
      fid_account = Freshid::V2::Models::Account.find_by_domain(sandbox_account_domain, org_domain)
      ::Config.clear_cache_for(:sandbox_config) if ::Config.send(:get_from_cache, :sandbox_config) || ::Config.send(:fetch_from_db, :sandbox_config)
      return if fid_account.blank?
      resp = fid_account.destroy(org_domain)
      Rails.logger.info("FID Account delete Response for #{sandbox_account_domain} - #{resp&.inspect}")
    end
    # rubocop:enable Rails/DynamicFindBy

    def perform_sb_destroy(sandbox_account_id, workspace, single_workspace_destroy)
      sandbox_account_domain = nil
      sandbox_freshid_account_id = nil
      Sharding.select_sandbox_shard do
        sandbox_account = Account.fetch_by_id(sandbox_account_id).make_current
        sandbox_account_domain = sandbox_account.full_domain
        sandbox_freshid_account_id = sandbox_account.freshid_account_id
        single_workspace_destroy ? clear_ws_sandbox_config(workspace.display_id, :prod) : perform_sandbox_destroy(sandbox_account)
      end
      return sandbox_account_domain, sandbox_freshid_account_id
    end

    def raise_destroy_error(error_msg, current_account, sandbox_account_id, args, sandbox_job)
      send_error_notification(error_msg, I18n.t('sandbox.destroy_sandbox'), current_account.id, sandbox_account_id)
      raise_ticket(SB_DESTROY_ERROR_EMAIL, I18n.t('sandbox.destroy_sandbox_failure'), current_account, args[:current_user_email]) if args[:current_user_email]
      sandbox_job.mark_as_error!(error_msg) if sandbox_job.present?
      Rails.logger.error("Sandbox Exception while destroying sandbox account: #{current_account.id} \n#{error_msg}")
    end

    def post_destroy_activities(args, prod_account, sandbox_account_id, single_workspace_destroy, sandbox_account_domain, sandbox_freshid_account_id)
      create_tag = args[:create_tag].present? && args[:create_tag].to_s === 'true'.freeze
      create_sync_logs(sandbox_account_id, prod_account.id, 'v2') if create_tag
      update_user_type_for_new_users(sandbox_freshid_account_id, sandbox_account_domain, args[:new_user_ids]) if args[:new_user_ids].present? && prod_account.freshid_org_v2_enabled? && !single_workspace_destroy
      clear_configuration(prod_account.id, sandbox_account_id, single_workspace_destroy)
      send_notification(SB_DESTROY_EMAIL, I18n.t('sandbox.destroy_success'), Account.current, args[:current_user_email]) if args[:current_user_email]
      if !single_workspace_destroy && prod_account.old_sandbox?
        ::SeedFixtures::HrDataManagementConfig.new(prod_account).seed_data(true)
        prod_account.contact_form.clear_contact_fields_cache
        prod_account.clear_account_additional_settings_from_cache
      end
      activation_migration
      MigrationService::Steps::OrganizeWs::ApiNamePopulator.try_enqueue_api_name_populator(prod_account, 'LegacySandboxDestroy',
        requisites: {account_is_production_instance: true})
    end
  end
end
