# frozen_string_literal: true
module BusinessHour
  class TimescoreMigrator
    STOP_MIGRATION_KEY = 'STOP_TIMESCORE_MIGRATION'.freeze
    MIGRATION_COMPLETED_SHARDS = 'TIMESCORE_MIGRATION_COMPLETED_SHARDS'.freeze
    LAST_COMPLETED_ACCOUNT_KEY = 'TIMESCORE_MIGRATION_LAST_COMPLETED_ACCOUNT_%{shard_name}'.freeze

    EXPIRE_TIME = 86400
    SLEEP_INTERVAL_ACCOUNT_COUNT = 300
    SLEEP_TIME = 2

    attr_reader :shards, :sleep_time, :timescore_updater_class, :sleep_interval_count, :expiry_time, :options

    def initialize(args:, timescore_updater_class: TimeScore::Updater)
      @shards = args[:shards] || Sharding.all_shards
      @sleep_time = args[:sleep_time] || SLEEP_TIME
      @sleep_interval_count = args[:sleep_interval_count] || SLEEP_INTERVAL_ACCOUNT_COUNT
      @options = args[:options] || {}
      @expiry_time = args[:expiry_time] || EXPIRE_TIME
      @timescore_updater_class = timescore_updater_class
    end

    def migrate_timescores
      shards.each do |shard_name|
        log_info("Business calendar timescore migration for shard #{shard_name} started")
        process_shard(shard_name)

        return if stop_migration?
        log_info("Business calendar timescore migration for shard #{shard_name} completed")
      end
    end

    private

    def process_shard(shard_name)
      return if migration_completed_for_shard?(shard_name)

      process_accounts(shard_name)

      return if stop_migration?

      mark_shard_as_complete(shard_name)
      set_expiry_for_redis_keys(shard_name)
    end

    def process_accounts(shard_name)
      processed_account_count = 0

      Sharding.run_on_shard(shard_name) do
        Sharding.run_on_replica do
          AccountIterator.each(account_iterator_options(shard_name)) do |account|
            break if stop_migration?

            processed_account_count += 1
            update_timescore(account)
            update_last_completed_account(shard_name, account.id)

            sleep(sleep_time) if (processed_account_count % sleep_interval_count) == 0
          end
        end
      end
    end

    def update_timescore(account)
      log_info("Business calendar timescore migration started for account - #{account.id}")

      account.business_calendar.each do |calendar|
        next unless calendar.work_schedules.exists?

        day_type, days = calendar.fullweek ? [:holiday, calendar.holiday_data.map(&:first)] : [:workday, calendar.weekdays]
        next if days.empty?

        timescore_updater_class.new(business_calendar: calendar, days: days, day_type: day_type, action: :update).call
      end

      log_info("Business calendar timescore migration completed for account - #{account.id}")
    end

    def migration_completed_for_shard?(shard_name)
      BaseRedis.sismember?(MIGRATION_COMPLETED_SHARDS, shard_name)
    end

    def mark_shard_as_complete(shard_name)
      BaseRedis.sadd(MIGRATION_COMPLETED_SHARDS, shard_name)
    end

    def set_expiry_for_redis_keys(shard_name)
      BaseRedis.set_expiry(last_completed_account_key(shard_name), expiry_time)
      BaseRedis.set_expiry(MIGRATION_COMPLETED_SHARDS, expiry_time)
    end

    def update_last_completed_account(shard_name, account_id)
      BaseRedis.set_key(last_completed_account_key(shard_name), account_id)
    end

    def last_completed_account_key(shard_name)
      LAST_COMPLETED_ACCOUNT_KEY % { shard_name: shard_name }
    end

    def last_completed_account_id(shard_name)
      BaseRedis.get_key(last_completed_account_key(shard_name))&.to_i || 0
    end

    def account_iterator_options(shard_name)
      find_in_batches_options(shard_name).merge(options)
    end

    def find_in_batches_options(shard_name)
      { find_in_batches: { start: last_completed_account_id(shard_name) } }
    end

    def stop_migration?
      BaseRedis.get_key(STOP_MIGRATION_KEY).eql?('true')
    end

    def log_info(message)
      TaggedLogWriter.error(msg: message, tag: 'TIMESCORE_MIGRATION')
    end
  end
end
