# frozen_string_literal: true

module BulkImport
  # A retry wrapper for SidekiqWorker.enqueue to ensure all bulk import jobs are enqueued successfully.
  # This module provides exponential backoff retry logic using delayed re-enqueue to handle temporary failures
  # like Redis connection issues, DB connection pool failures, network timeouts, or Redis being temporarily unavailable.
  #
  # Retry count is tracked in the params to maintain state across retries.
  #
  # Usage:
  #   BulkImport::JobEnqueuer.enqueue(BulkImportProcessor, { job_id: <> })
  #
  # Configuration:
  #   MAX_RETRIES: Maximum number of retry attempts (default: 10)
  #   BASE_DELAY: Initial delay in seconds between retries (default: 10)
  #   MAX_DELAY: Maximum delay in seconds between retries (default: 30)
  #
  # Retry tracking:
  #   enqueue_retry_count: Internal key added to params to track retry attempts
  module JobEnqueuer
    MAX_RETRIES = 10
    BASE_DELAY = 15 # seconds
    MAX_DELAY = 300 # seconds
    RETRY_COUNT_KEY = :enqueue_retry_count

    # Enqueues a job with automatic retry logic using delayed re-enqueue
    # @param worker_class [Class] The Sidekiq worker class to enqueue
    # @param params [Hash] Parameters to pass to the worker
    # @param at [Float, nil] Optional scheduled time for the job
    # @return [String] The Sidekiq job ID (jid)
    # @raise [StandardError] if max retries exceeded
    def self.enqueue(worker_class, params)
      retry_count = params.delete(RETRY_COUNT_KEY) || 0
      check_retry_limit!(worker_class, retry_count)
      check_db_availability(worker_class, retry_count)
      SidekiqWorker.enqueue(worker_class, params)
    rescue => e
      handle_enqueue_failure(e, worker_class, params, retry_count)
    end

    # Enqueues multiple jobs in bulk with automatic retry logic using delayed re-enqueue
    # @param worker_class [Class] The Sidekiq worker class to enqueue
    # @param jobs_params [Array<Hash>] Array of parameter hashes for each job
    # @return [Array<String>] Array of Sidekiq job IDs
    # @raise [StandardError] if max retries exceeded
    def self.push_bulk(worker_class, jobs_params)
      return [] if jobs_params.empty?
      retry_count = jobs_params.first.delete(RETRY_COUNT_KEY) || 0
      check_retry_limit!(worker_class, retry_count)
      check_db_availability(worker_class, retry_count)
      job_ids = ::SidekiqWorker.push_bulk(worker_class, jobs_params)
      raise ::StandardError, "Bulk import bulk job push failed" unless job_ids.present? && job_ids.size == jobs_params.size
      job_ids
    rescue => e
      handle_bulk_enqueue_failure(e, worker_class, jobs_params, retry_count)
    end

    # Handles enqueue failure by scheduling a retry via BulkImportEnqueueRetryWorker
    # @param error [Exception] The exception that occurred
    # @param worker_class [Class] The Sidekiq worker class
    # @param params [Hash] Original params
    # @param retry_count [Integer] Current retry count
    # @raise [StandardError] if this is a non-retryable error or re-enqueue fails
    def self.handle_enqueue_failure(error, worker_class, params, retry_count)
      ::Current::SidekiqPayloadToS3.enable_sidekiq_payload_to_s3!
      ::Rails.logger.info(
        "BulkImport Single Job Enqueuer: JobId=#{params[:job_id]} " \
          "worker=#{worker_class.name} attempts=#{retry_count}"
      )
      new_retry_count = retry_count + 1
      raise error if new_retry_count >= MAX_RETRIES
      delay = calculate_delay(new_retry_count)
      enqueue_retry_worker(worker_class, params, new_retry_count, delay, bulk: false)
    end

    # Handles bulk enqueue failure by scheduling a retry via BulkImportEnqueueRetryWorker
    # @param error [Exception] The exception that occurred
    # @param worker_class [Class] The Sidekiq worker class
    # @param jobs_params [Array<Hash>] Original jobs params
    # @param retry_count [Integer] Current retry count
    # @raise [StandardError] if this is a non-retryable error or re-enqueue fails
    def self.handle_bulk_enqueue_failure(error, worker_class, jobs_params, retry_count)
      ::Rails.logger.info(
        "BulkImport Bulk Job Enqueuer: JobId=#{jobs_params.first[:job_id]} " \
          "worker=#{worker_class.name} attempts=#{retry_count}"
      )
      new_retry_count = retry_count + 1
      raise error if new_retry_count >= MAX_RETRIES
      delay = calculate_delay(new_retry_count)
      enqueue_retry_worker(worker_class, jobs_params, new_retry_count, delay, bulk: true)
    end

    # Enqueues the retry worker with a delay to retry the original enqueue
    # @param worker_class [Class] The original worker class to enqueue
    # @param params [Hash, Array] Original params (single) or jobs_params (bulk)
    # @param retry_count [Integer] New retry count
    # @param delay [Float] Delay in seconds before retry
    # @param bulk [Boolean] Whether this is a bulk enqueue
    def self.enqueue_retry_worker(worker_class, params, retry_count, delay, bulk:)
      retry_args = {
        worker_class: worker_class.name,
        params: params,
        retry_count: retry_count,
        bulk: bulk
      }
      ::SidekiqWorker.enqueue_at(delay.seconds.from_now, ::BulkImportEnqueueRetryWorker, retry_args)
    end

    # Checks if max retry limit has been exceeded
    # @param retry_count [Integer] Current retry count
    # @param worker_class [Class] The Sidekiq worker class
    # @raise [StandardError] if max retries exceeded
    def self.check_retry_limit!(worker_class, retry_count)
      return if retry_count < MAX_RETRIES
      error_msg = "BulkImportJobEnqueuer: Max retries exceeded - " \
        "worker=#{worker_class.name} attempts=#{retry_count}"
      raise ::StandardError, error_msg
    end

    # Checks for DB bottleneck and re-enqueues with delay if detected
    # @param worker_class [Class] The Sidekiq worker class
    # @param retry_count [Integer] Current retry count
    # @raise [StandardError] if DB bottleneck is detected (triggers retry)
    def self.check_db_availability(worker_class, retry_count)
      return unless db_bottleneck?
      shard_name = ::Account.current.from_shard
      account_id = ::Account.current.id
      raise ::StandardError, "DB Bottleneck detected: Delaying job - worker=#{worker_class.name} shard_name=#{shard_name} account_id=#{account_id} retry_count=#{retry_count}"
    end

    # Checks if DB bottleneck exists
    # @return [Boolean] true if bottleneck detected, false otherwise
    def self.db_bottleneck?
      InfraAlertProcessor::ProcessRdsAlert.having_bottleneck?(::Account.current.from_shard)
    rescue => e
      ::Rails.logger.error "Error checking DB bottleneck: #{e.message}"
      false
    end

    # Prepares bulk job arguments in the format expected by Sidekiq::Client.push_bulk
    # @param worker_class [Class] The Sidekiq worker class
    # @param jobs_params [Array<Hash>] Array of parameter hashes for each job
    # @return [Hash] Formatted bulk job arguments
    def self.prepare_bulk_job_args(worker_class, jobs_params)
      first_job = jobs_params.first
      {
        'class' => worker_class,
        'args' => jobs_params.map { |params| [params] },
        'belongs_to_account' => true,
        'account_id' => first_job[:account_id],
        'uuid' => ::Thread.current[:message_uuid],
        'enqueueing_class' => ::SidekiqWorker::CLASS_MAPPING[:sidekiq_worker]
      }.compact
    end

    # Calculates delay with exponential backoff
    # @param retry_count [Integer] Current retry count
    # @return [Integer] Delay in seconds
    def self.calculate_delay(retry_count)
      [BASE_DELAY * (2**(retry_count - 1)), MAX_DELAY].min
    end
  end
end
