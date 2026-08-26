# frozen_string_literal: false
class RecurringJobsStatus < ApplicationRecord
  self.table_name = 'recurring_jobs_statuses'
  self.primary_key = :id

  enum job_type: {
    sla: 1,
    ola: 2,
    supervisor: 3,
  }

  enum status: {
    enqueued: 1,
    running: 2
  }

  validates :job_type, uniqueness: { scope: [:account_id, :workspace_id, :job_id] }

  STALE_PERIOD = 2.5.hours

  def self.can_skip_job_enqueue?(account_id:, workspace_id: nil, job_type:, job_id:)
    begin
      active_job = find_by(account_id: account_id, workspace_id: workspace_id, job_type: job_type, job_id: job_id)
      return true if active_job && active_job.updated_at > STALE_PERIOD.ago
      run_on_primary_with_transaction do
        current_job = find_by(account_id: account_id, workspace_id: workspace_id, job_type: job_type)
        if current_job.nil?
          create(account_id: account_id, workspace_id: workspace_id, job_type: job_type, job_id: job_id, status: :enqueued)
        else
          current_job.update(account_id: account_id, workspace_id: workspace_id, job_type: job_type, job_id: job_id, status: :enqueued)
        end
      end
      false
    rescue => e
      Rails.logger.info("Error while checking if recurring job can be skipped for account_id: #{account_id}, workspace_id: #{workspace_id}, job_type: #{job_type}, job_id: #{job_id}. Error: #{e.inspect} Backtrace: #{e.backtrace.join("\n")}")
      false
    end
  end

  def self.update_running(account_id:, workspace_id: nil, job_type:, job_id: nil)
    begin
      active_job = find_by(account_id: account_id, workspace_id: workspace_id, job_type: job_type, job_id: job_id, status: :enqueued)
      run_on_primary_with_transaction do
        active_job&.update(status: :running)
      end
      active_job
    rescue => e
      Rails.logger.info("Error while updating recurring job status for account_id: #{account_id}, workspace_id: #{workspace_id}, job_type: #{job_type}, job_id: #{job_id}. Error: #{e.inspect} Backtrace: #{e.backtrace.join("\n")}")
      false
    end
  end

  def self.run_on_primary_with_transaction
    Sharding.run_on_primary do
      ActiveRecord::Base.transaction do
        yield
      end
    end
  end
end
