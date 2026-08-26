# frozen_string_literal: true

module Sandbox
  class ConflictWorker < BaseWorker
    include Sandbox::HelperMethods
    include Sandbox::Helper::ConflictHelper

    sidekiq_options queue: :legacy_sandbox

    # rubocop:disable Metrics/AbcSize
    def perform(args)
      begin
        conflict_job = search_sandbox_job(args[:prod_account_id], Account.current.id, SandboxJob::JOB_TYPES[:resolve_conflict], SandboxJob::STATUSES[:in_progress], args[:workspace_id]).last
        diff_job = search_sandbox_job(args[:prod_account_id], Account.current.id, SandboxJob::JOB_TYPES[:diff_calculation], SandboxJob::STATUSES[:in_progress], args[:workspace_id]).last
        @diff_data = get_system_diff(args[:prod_account_id], Account.current.id, args[:workspace_id])
        @ui_diff_data = ui_diff(args[:prod_account_id], Account.current.id, args[:workspace_id])
        handle_conflict args
        conflict_job.mark_as_completed!
      rescue => e
        error_msg = "#{e}\nMessage - #{e.message}\nBacktrace -\n#{e.backtrace.join("\n")}"
        conflict_job.mark_as_error!(error_msg) if conflict_job
        diff_job.mark_as_completed! if diff_job
        send_error_notification(error_msg, I18n.t('sandbox.conflict_sandbox'), Account.current.prod_account_id, Account.current.id)
        Rails.logger.error("Sandbox Exception while resolving conflict: #{Account.current.id} \t#{error_msg}")
        NewRelic::Agent.notice_error(e, {description: "Error while resolving conflict for account id - #{Account.current.id}\nError Message - #{error_msg}"})
      ensure
        diff_job.mark_as_completed!
        ActsAsTenant.current_tenant = nil
        update_conflict_status(@diff_data)
        update_diff_to_s3(args[:prod_account_id], Account.current.id, @diff_data, @ui_diff_data, args[:workspace_id])
      end
    end
    # rubocop:enable Metrics/AbcSize
  end
end
