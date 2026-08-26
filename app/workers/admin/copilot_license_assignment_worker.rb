# frozen_string_literal: true

module Admin
  class CopilotLicenseAssignmentWorker < BaseWorker
    sidekiq_options queue: :copilot_license_assignment, retry: 3

    # This runs when ALL 3 Sidekiq retries are exhausted
    sidekiq_retries_exhausted do |job, exception|
      args = job['args'].first.with_indifferent_access
      account_id = args[:account_id]
      job_id = job['jid'] # Use Sidekiq's JID
      current_user_id = args[:current_user_id]

      Sharding.select_shard_of(account_id) do
        account = Account.fetch_by_id(account_id)
        next unless account

        account.make_current
        ActsAsTenant.current_tenant = account

        # Send failure email to admins with whatever was processed so far
        Admin::AdminLicenseNotificationWorker.perform_async(
          account_id: account_id,
          job_id: job_id,
          status: :job_failed.to_s,
          error: exception.message,
          current_user_id: current_user_id
        )
      rescue => e
        Rails.logger.error "CopilotLicenseAssignmentWorker - Error enqueuing admin notification - job_id=#{job_id}, account_id=#{account_id}, error=#{e.message}"
      end
      sidekiq_retry_handler(job, exception)
    end

    def perform(args)
      args.symbolize_keys!
      @account_id = args[:account_id]
      @job_id = jid
      @agent_ids = args[:agent_ids] || []

      account = setup_account(@account_id)
      return unless account

      setup_user(account, args[:current_user_id])
      execute_service(account, @agent_ids)

      # Admin notification is triggered from service on completion
    rescue => e
      Rails.logger.error "CopilotLicenseAssignmentWorker failed: #{e.message}"
      raise
    ensure
      cleanup
    end

    private

    def setup_account(account_id)
      account = Account.current || Account.fetch_by_id(account_id)
      return unless account

      account.make_current
      ActsAsTenant.current_tenant = account
      account
    end

    def setup_user(account, current_user_id)
      return unless current_user_id

      user = account.users.find_by(id: current_user_id)
      return unless user

      user.make_current
      TimeZone.set_time_zone
    end

    def execute_service(account, agent_ids)
      service = CopilotLicenseAssignmentService.new(
        account: account,
        job_id: jid,
        agent_ids: agent_ids,
        current_user: User.current
      )
      service.call
    end

    def cleanup
      User.reset_current_user
      Account.reset_current_account
      ActsAsTenant.current_tenant = nil
    end
  end
end
