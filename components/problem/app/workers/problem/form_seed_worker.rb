# frozen_string_literal: true

module Problem
  class FormSeedWorker < BaseWorker
    sidekiq_options queue: :signup, retry: 3

    LOG_TAG = 'ProblemFormSeedWorker'

    sidekiq_retries_exhausted do |msg, ex|
      Rails.logger.tagged(LOG_TAG) do
        Rails.logger.error(
          "Retries exhausted for account: #{msg['args']&.first&.dig('current_account_id')}, " \
          "workspace: #{msg['args']&.first&.dig('workspace_id')} - #{ex&.message}"
        )
      end
      sidekiq_retry_handler(msg, ex)
    end

    def perform(args)
      @args = args
      Sharding.admin_select_shard_of(args[:current_account_id]) do
        set_current(args)
        execute_seed
      end
    end

    private

    def set_current(args)
      @account = Account.fetch_by_id(args[:current_account_id]).make_current
      @workspace_id = args[:workspace_id]
      Account.current.workspaces_from_cache_by_display_ids[@workspace_id.to_i]&.make_current if @workspace_id.present?
    end

    def execute_seed
      log_info("Starting problem form seeding for account: #{@account.id}, workspace: #{@workspace_id}")

      seed_global_form
      seed_workspace_form

      log_info("Completed problem form seeding for account: #{@account.id}, workspace: #{@workspace_id}")
    rescue => e
      log_error("Failed problem form seeding for account: #{@account.id}, workspace: #{@workspace_id}", e)
      raise
    end

    def seed_global_form
      log_info("Seeding global problem form for account: #{@account.id}")
      Seeds::Account::Itsm::ProblemGlobalForm.call
    end

    def seed_workspace_form
      return if @workspace_id.to_i == ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID

      log_info("Seeding workspace problem form for workspace: #{@workspace_id}")
      Seeds::Workspace::Itsm::ProblemForm.new(workspace_id: @workspace_id).seed_workspace_problem_form
    end

    def log_info(message)
      Rails.logger.tagged(LOG_TAG) { Rails.logger.info(message) }
    end

    def log_error(message, error)
      Rails.logger.tagged(LOG_TAG) do
        Rails.logger.error("#{message} - #{error.message}\n#{error.backtrace&.first(10)&.join("\n")}")
      end
      NewRelic::Agent.notice_error(error, description: "#{message} - account: #{@account&.id}, workspace: #{@workspace_id}")
    end
  end
end
