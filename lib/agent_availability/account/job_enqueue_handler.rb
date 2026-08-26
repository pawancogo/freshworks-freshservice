# frozen_string_literal: true
module AgentAvailability
  module Account
    class JobEnqueueHandler
      BATCH_SIZE = 500

      attr_reader :time, :shard, :day_type, :time_score, :job_type

      def initialize(args:)
        @time = Time.iso8601(args[:time])
        @shard = args[:shard]
        @day_type = args[:day_type]
        @time_score = args[:time_score]
        @job_type = args[:job_type]
      end

      def call
        process_accounts_in_batches
      end

      private

      def process_accounts_in_batches
        Sharding.run_on_shard(shard) do
          Sharding.run_on_replica do
            account_ids.each_slice(BATCH_SIZE) do |batch|
              next if JobStatusTracker.batch_already_processed?(processed_account_redis_key, batch.first)

              batch.each { |account_id| process_account(account_id) }
              JobStatusTracker.update_last_processed_account(processed_account_redis_key, batch.last)
            end
          end
        end
      end

      def process_account(account_id)
        begin
          account = ::Account.fetch_by_id(account_id)

          return unless account
          return if account.subscription_from_cache.suspended?

          account.make_current
          enqueue_availability_update_job(account_id) if account.itsm_agent_availability?
        rescue => e
          log_availability_enqueue_error(e)
        ensure
          ::Account.reset_current_account
        end
      end

      def enqueue_availability_update_job(account_id)
        SidekiqWorker.enqueue(AgentAvailability::Account::Updater, { account_id: account_id, job_type: job_type, time_score: time_score, day_type: day_type, business_calendar_ids: accounts_with_business_calendars[account_id]})
      end

      def account_ids
        @account_ids ||= accounts_with_business_calendars.keys.sort
      end

      def accounts_with_business_calendars
        @accounts_with_business_calendars ||= BusinessCalendarFetcher.new(redis_key: availability_redis_key, time: time, day_type: day_type).call
      end

      def processed_account_redis_key
        JobStatusTracker.last_processed_account_key(day_type, job_type, shard, time_score)
      end

      def availability_redis_key
        RedisKeyUtil.build_key(day_type: day_type, type: job_type, shard: shard)
      end

      def log_availability_enqueue_error(err)
        TaggedLogWriter.error(
          msg: "Error while enqueuing availability update job for account: #{::Account.current&.id} - #{err.message}\n#{err.backtrace.join("\n")}",
          tag: 'AGENT-AVAILABILITY-ACCOUNT-JOB-FAILURE'
        )
      end
    end
  end
end
