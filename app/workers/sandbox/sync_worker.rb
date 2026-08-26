module Sandbox
  class SyncWorker < BaseWorker
    include Sandbox::HelperMethods
    include Sandbox::Helper::SyncHelper
    include Sandbox::Handler::ImportHandler
    include Sandbox::Helper::DestroyHelper

    sidekiq_options :queue => :sandbox

    def perform args
      begin
        current_account = Account.current
        sandbox_account_id = current_account.sandbox_account_id
        ActsAsTenant.current_tenant = Account.current
        Thread.current[:sandbox_sync] = true
        current_account.workspaces.find_by(display_id: args[:workspace_id]).make_current
        branch_diff = get_diff_content(current_account.id,sandbox_account_id)
        current_account.users.find_by(email: args[:current_user_email]).try(:make_current)
        @sandbox_job = nil
        load_sandbox_job(current_account.id, sandbox_account_id, args)
        if branch_diff.present?
          wf_user_ids = get_requesters_from_sandbox if current_account.freshid_v2_restricted_requester? || (current_account.freshid_phase3_enabled? && (current_account.msp_enabled? || current_account.multi_account_msp_enabled?))
          raise 'Diff Not yet Generated' if branch_diff.key?(:status) && [DIFF_QUEUED, DIFF_ERROR].include?(branch_diff[:status])
          conflict = branch_diff.values.detect { |hash| hash.key?(:conflict) } unless Account.current.v2_sandbox?
          exp_msg = "Conflict Found in the Generated DIFF in modules #{conflict_modules(branch_diff).map(&:to_s)}" if conflict
          raise exp_msg if conflict
          validate_diff(branch_diff, current_account.id, sandbox_account_id) and return if args[:validate_sync]
          @sandbox_job.update_progress(Sandbox::Constants::SYNC_STATE[:get_diff])
          pre_data_migration_activities
          import_diff(branch_diff,args[:retry_sync])

          # if it is something other than  unique error - then escalate.
          if @validation_error
            @sandbox_job.additional_data = @validation_error_message
            @sandbox_job.update_attribute(:status,SandboxJob::STATUSES[:validation_error])
            send_notification(SB_SYNC_VALIDATION_ERROR_EMAIL, I18n.t('sandbox.sync_sandbox_failure'),current_account,args[:current_user_email])
          else
            @sandbox_job.mark_as_completed!
            post_data_migration_activities(@import_mapper_info,branch_diff)
            send_notification(SB_SYNC_EMAIL, I18n.t('sandbox.sync_success'),Account.current,args[:current_user_email])
            create_sandbox_job(current_account.id, sandbox_account_id, SandboxJob::JOB_TYPES[:destroy_sandbox], Workspace.current.display_id)
            if current_account.freshid_v2_restricted_requester? || (current_account.freshid_phase3_enabled? && (current_account.msp_enabled? || current_account.multi_account_msp_enabled?))
              users_created_in_sandbox = @import_mapper_info[:User]&.values
              if users_created_in_sandbox.present?
                wf_user_ids << users_created_in_sandbox
                wf_user_ids.flatten!.uniq!
              end
            end
            destroy_sandbox(current_account, sandbox_account_id, wf_user_ids, args[:current_user_email])
          end
        else
          raise "Diff Not yet Generated"  if branch_diff.nil?
          @sandbox_job.mark_as_completed!
          return if args[:validate_sync]
          send_notification(SB_SYNC_EMAIL, I18n.t('sandbox.sync_success'), Account.current, args[:current_user_email])
          create_sandbox_job(current_account.id, sandbox_account_id, SandboxJob::JOB_TYPES[:destroy_sandbox], Workspace.current.display_id)
          destroy_sandbox(current_account, sandbox_account_id, [], args[:current_user_email])
        end
      rescue => e
        error_msg = "#{e}\nMessage - #{e.message}\nBacktrace -\n#{e.backtrace.join("\n")}"
        send_error_notification(error_msg,I18n.t('sandbox.sync_sandbox'),current_account.id,sandbox_account_id) unless current_account.sandbox_account_id.nil?
        Rails.logger.error("Sandbox Exception while validating sync: #{current_account.id} \n#{error_msg}") if args[:validate_sync]
        raise_ticket(SB_SYNC_ERROR_EMAIL, I18n.t('sandbox.sync_sandbox_failure'), current_account, args[:current_user_email]) if current_account.sandbox_account_id.present? && !args.dig(:validate_sync)
        Rails.logger.error("Sandbox Exception while syncing diff in prod account: #{current_account.id} \n#{error_msg}") unless args[:validate_sync]
        @sandbox_job.mark_as_error!(error_msg) if @sandbox_job
        NewRelic::Agent.notice_error(e,{:description =>"Error while sync data for account id - #{current_account.id}\nError Message - #{error_msg}"})
      ensure
        ActsAsTenant.current_tenant = nil
        Thread.current[:sandbox_sync] = nil
      end
    end

    private

    def destroy_sandbox(current_account, sandbox_account_id, wf_user_ids, current_user_email)
      destory_workspace_config(current_account, sandbox_account_id, Workspace.current.display_id) and return if any_other_active_sandbox_available?(current_account, current_account.sandbox_account_id)
      SidekiqWorker.enqueue(Sandbox::DestroyWorker, {
        account_id: current_account.id,
        current_user_email: current_user_email,
        new_user_ids: wf_user_ids,
        sandbox_account_id: sandbox_account_id,
        create_tag: true,
        workspace_id: Workspace.current.display_id
      })
    end

    def conflict_modules(branch_diff)
      branch_diff.collect { |key, value| key if value.key?(:conflict) }.compact
    end
  end
end
