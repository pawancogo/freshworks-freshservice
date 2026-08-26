# frozen_string_literal: true

module Escalation
  # Class-level coordination of Redis markers and Sidekiq for escalation runs.
  class Trigger
    ESCALATION_KEY_TTL_SECONDS_IN_SECONDS = 300
    WORKER_BUSY_REQUEUE_DELAY_SECONDS = 60
    DEQUEUE_GUARD_MAX_ATTEMPTS = 3

    class << self
      # @return [Boolean] +true+ if a worker was started or a busy-path retry was scheduled; +false+ if deduped or lost SET NX race
      def send_to_sidekiq!(job_args)
        enqueue_key = escalation_redis_key(job_args, Redis::RedisKeys::ESCALATION_ENQUEUE)
        processing_key = escalation_redis_key(job_args, Redis::RedisKeys::ESCALATION_PROCESSING)

        if BaseRedis.key_exists?(enqueue_key)
          # Job is already enqueued already. Latest triggers will be taken care. Return from here.
          Rails.logger.info("[Escalation] #{enqueue_key} Job already enqueued. Skipping this run")
          false
        elsif BaseRedis.key_exists?(processing_key)
          # Job is still processing. Also, no other jobs are enqueued as well. Requeue after some time.
          BaseRedis.set_key_with_expiry(enqueue_key, ESCALATION_KEY_TTL_SECONDS_IN_SECONDS, '1', true)
          Rails.logger.info("[Escalation] #{processing_key} | Job already in progress |  Enqueue after #{WORKER_BUSY_REQUEUE_DELAY_SECONDS} seconds")
          SidekiqWorker.enqueue_at(WORKER_BUSY_REQUEUE_DELAY_SECONDS.seconds.from_now, ::Escalation::EscalationWorker, job_args)
          true
        else
          # If acquired fails unexpectedly, return
          acquired = BaseRedis.set_key_with_expiry(enqueue_key, ESCALATION_KEY_TTL_SECONDS_IN_SECONDS, '1', true)
          if !acquired
            Rails.logger.info("[Escalation] #{processing_key} |Job already in progress | Skipping this run")
            return false
          end

          SidekiqWorker.enqueue(::Escalation::EscalationWorker, job_args)
          true
        end
      end

      # Worker path: consume pending marker, claim active run with NX; schedule retries on failure.
      # @return [String, nil] processing Redis key if claim succeeded; +nil+ otherwise
      def acquire_processing_key!(job_args)
        enqueue_key = escalation_redis_key(job_args, Redis::RedisKeys::ESCALATION_ENQUEUE)
        processing_key = escalation_redis_key(job_args, Redis::RedisKeys::ESCALATION_PROCESSING)

        set_processing_key = BaseRedis.set_key_with_expiry(processing_key, ESCALATION_KEY_TTL_SECONDS_IN_SECONDS, '1', true)

        if set_processing_key
          BaseRedis.remove_key(enqueue_key)
          return processing_key
        end

        schedule_retry!(
          job_args,
          reason: 'job_in_progress_while_dequeue',
          max_attempts: DEQUEUE_GUARD_MAX_ATTEMPTS
        )
        nil
      end

      def schedule_retry!(job_args, reason:, max_attempts:)
        next_attempt = job_args[:attempt_count].to_i + 1
        if next_attempt > max_attempts
          Rails.logger.warn("[Escalation] schedule retry #{reason} max attempts (#{max_attempts}) exceeded")
          return
        end

        SidekiqWorker.enqueue_at(
          WORKER_BUSY_REQUEUE_DELAY_SECONDS.seconds.from_now,
          ::Escalation::EscalationWorker,
          job_args.merge(attempt_count: next_attempt)
        )
        Rails.logger.info("[Escalation] schedule retry #{reason} #{next_attempt}/#{max_attempts} in #{WORKER_BUSY_REQUEUE_DELAY_SECONDS}s")
      end

      private

      def escalation_redis_key(job_args, key_type)
        key_type % {
          account_id: Account.current.id,
          module_type: job_args[:module_type],
          policy_type: job_args[:policy_type],
          entity_id: job_args[:entity_id]
        }
      end
    end
  end
end
