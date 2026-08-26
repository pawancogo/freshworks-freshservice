# frozen_string_literal: true
module AssetActivity
  class EnqueueWorker < BaseWorker
    sidekiq_options queue: :asset_activity_migration

    MAX_ENQUEUE_LIMIT = 1
    ENQUEUE_LIMIT_KEY = 'ASSET_ACTIVITY_REPORTING:ENQUEUE_MAX_LIMIT'
    WAIT_TIME_FOR_ENQUEUE = 2
    ENQUEUE_WAIT_TIME_KEY = 'ASSET_ACTIVITY_REPORTING:ENQUEUE_WAIT_TIME'
    PAUSE_TIME_FOR_ENQUEUE = 0
    NEXT_ASSET_WAIT_TIME_KEY = 'ASSET_ACTIVITY_REPORTING:NEXT_ASSET_WAIT_TIME'
    RATE_LIMIT = 500
    HYPERTRAIL_MAX_RATE_LIMIT_KEY = 'ASSET_ACTIVITY_REPORTING:HYPERTRAIL_MAX_RATE_LIMIT'

    LAST_COMPLETED_ACCOUNT_KEY = 'ASSET_ACTIVITY_REPORTING:LAST_COMPLETED_ACCOUNT'
    LAST_ENQUEUED_ASSET_ENTITY_KEY = 'ASSET_ACTIVITY_REPORTING:LAST_ENQUEUED_ASSET_ENTITY'
    ENQUEUE_FAILED_ASSETS_KEY = 'ASSET_ACTIVITY_MIGRATION_FAILED_ASSETS:%{account_id}'
    COMPLETED_ASSETS_KEY = 'ASSET_ACTIVITY_MIGRATION_COMPLETED_ASSETS_:%{account_id}'

    ENQUEUED_JOBS_COUNT_KEY = 'ASSET_ACTIVITY_MIGRATION_ENQUEUED_JOBS_COUNT:%{shard}'
    COMPLETED_JOBS_COUNT_KEY = 'ASSET_ACTIVITY_MIGRATION_COMPLETED_JOBS_COUNT:%{shard}'

    COMPLETED_ACCOUNTS_KEY = 'ASSET_ACTIVITY_REPORTING:ENQUEUE_COMPLETED_ACCOUNTS'
    ENQUEUE_FAILED_ACCOUNTS_KEY = 'ASSET_ACTIVITY_REPORTING:ENQUEUE_FAILED_ACCOUNTS'

    MIGRATION_STOP_KEY = 'ASSET_ACTIVITY_REPORTING:STOP_ENQUEUE_MIGRATION'

    PROD_DEPLOYMENT_TIME_IN_EPOCH = 1704290098.268000 # update this
    RELATIONSHIP_FIX_DEP_TIME_IN_EPOCH = 1708425319.654617 # update this
    MIGRATE_START_TIME_IN_EPOCH = 1672531200

    def perform(args)
      method_name = args[:method_name]
      params = args[:params]
      params.nil? ? send(method_name) : send(method_name, params)
    end

    def start_for_shard(shard_name)
      @completed_account = []
      @failed_account = []
      @skipped_account = []
      Sharding.run_on_shard(shard_name) do
        Sharding.run_on_replica do
          begin
            Rails.logger.info "Enqueuing started for asset activity reporting migration for #{shard_name}"
            AccountIterator.each(joins: [:subscription, :features], conditions: ['accounts.created_at < ? AND subscriptions.state in (?) AND features.type = ?', Time.at(RELATIONSHIP_FIX_DEP_TIME_IN_EPOCH).utc.to_fs(:db), %w[active], 'CmdbFeature']) do |account|
              if stop_migration?
                Rails.logger.info("Stoped enqueueing assets activity reporting migration workers for account #{account.id}")
                break
              elsif skip_account?(account.id)
                Rails.logger.info "Skipping enqueueing assets activity reporting migration workers for account #{account.id}"
                @skipped_account << account.id
                next
              else
                migrate(account)
              end
            end
          rescue => e
            puts e.message
          ensure
            print_account_status
          end
        end
      end
      if stop_migration?
        Rails.logger.info "Enqueuing stopped for asset activity reporting migration for #{shard_name}"
      else
        Rails.logger.info "Enqueuing completed for asset activity reporting migration for #{shard_name}"
      end
    end

    def start_for_accounts(account_ids)
      @completed_account = []
      @failed_account = []
      @skipped_account = []
      account_ids.each do |account_id|
        Sharding.select_shard_of(account_id) do
          Sharding.run_on_replica do
            begin
              Rails.logger.info("Stoped enqueueing assets activity reporting migration workers for account #{account_id}") and break if stop_migration?
              Rails.logger.info "Skipping enqueueing assets activity reporting migration workers for account #{account_id}" and @skipped_account << account_id and next if skip_account?(account_id)
              account = Account.fetch_by_id(account_id).make_current
              Rails.logger.info "Skipping enqueueing assets activity reporting migration criteria not met for account #{account_id}" and next unless account.subscription.active? and account.features_included?(:cmdb)
              migrate(account)
            rescue => e
              puts e.message
            ensure
              print_account_status
            end
          end
        end
      end
    end

    def start_for_failed_accounts
      @completed_account = []
      @failed_account = []
      @skipped_account = []
      last_enqueued_account = BaseRedis.get_key(LAST_COMPLETED_ACCOUNT_KEY)&.to_i || 0
      account_ids = BaseRedis.smembers(ENQUEUE_FAILED_ACCOUNTS_KEY).map(&:to_i).sort.select { |account_id| account_id > last_enqueued_account }
      account_ids.each do |account_id|
        Sharding.select_shard_of(account_id) do
          Sharding.run_on_replica do
            begin
              Rails.logger.info("Stoped enqueueing assets activity reporting migration workers for account #{account_id}") and break if stop_migration?
              account = Account.fetch_by_id(account_id).make_current
              last_enqueued_asset_entity = BaseRedis.get_value_from_hash_key(LAST_ENQUEUED_ASSET_ENTITY_KEY, account.id)&.to_i || 0
              asset_ids = BaseRedis.smembers(ENQUEUE_FAILED_ASSETS_KEY % {account_id: account.id}).map(&:to_i).sort.select { |asset_id| asset_id > last_enqueued_asset_entity }
              remove_values_from_completed_and_failed_redis_key(asset_ids, account_id)
              puts "#{account_id}: #{asset_ids}\n\n"
              migrate(account, asset_ids)
            rescue => e
              puts e.message
            ensure
              print_account_status
            end
          end
        end
      end
    end

    private

    def remove_values_from_completed_and_failed_redis_key(asset_ids, account_id)
      BaseRedis.srem(COMPLETED_ACCOUNTS_KEY, account_id)
      BaseRedis.srem(ENQUEUE_FAILED_ACCOUNTS_KEY, account_id)
      BaseRedis.srem(COMPLETED_ASSETS_KEY % {account_id: account_id}, asset_ids)
      BaseRedis.srem(ENQUEUE_FAILED_ASSETS_KEY % {account_id: account_id}, asset_ids)
    end

    def migrate(account, asset_ids = [])
      Rails.logger.info 'Account object is nil' and return unless account
      begin
        Rails.logger.info "Started enqueueing assets activity reporting migration workers for account #{account.id}"
        last_enqueued_asset_entity = BaseRedis.get_value_from_hash_key(LAST_ENQUEUED_ASSET_ENTITY_KEY, account.id) || 0
        args = {
          acc_id: account.id,
          prod_deployment_end_time_in_epoch: PROD_DEPLOYMENT_TIME_IN_EPOCH,
          fix_deployment_end_time_in_epoch: RELATIONSHIP_FIX_DEP_TIME_IN_EPOCH,
          start_time_in_epoch: MIGRATE_START_TIME_IN_EPOCH
        }
        @shard_name = ShardMapping.lookup_with_account_id(args[:acc_id])&.shard_name
        condition = asset_ids.present? ? 'id IN (?)' : 'id > ? AND created_at < ?'
        condition_values = asset_ids.present? ? [asset_ids] : [last_enqueued_asset_entity, Time.at(RELATIONSHIP_FIX_DEP_TIME_IN_EPOCH).utc.to_fs(:db)]
        account.config_items.select(:id).where(condition, *condition_values).find_each(batch_size: 500) do |asset|
          args[:asset_id] = asset.id
          args[:allowed_hypertrial_rate_limit] = hypertrial_max_rate_limit
          args[:max_asset_jobs_per_unit_time] = max_enqueue_limit
          enqueue_asset(account, args)
          return if stop_migration?
          sleep(pause_time)
        end
        @completed_account << account.id
        BaseRedis.set_key(LAST_COMPLETED_ACCOUNT_KEY, account.id)
        BaseRedis.sadd(COMPLETED_ACCOUNTS_KEY, account.id)
        Rails.logger.info("Completed enqueueing assets activity reporting migration workers for account #{account.id}")
      rescue Sidekiq::Shutdown
        # BaseRedis.set_key(MIGRATION_STOP_KEY, 'true')
        Rails.logger.info("Setting MIGRATION_STOP_KEY: #{BaseRedis.get_key(MIGRATION_STOP_KEY)}")
      rescue => e
        Rails.logger.error "Exception occurred for account_id #{account.id} during enqueueing asset for activity reporting migration: #{e} - #{e.backtrace[0..3].join("\n")}"
        add_to_failed_accounts(account.id)
        @failed_account << account.id
      ensure
        Account.reset_current
      end
    end

    def hypertrial_max_rate_limit
      BaseRedis.get_key(HYPERTRAIL_MAX_RATE_LIMIT_KEY)&.to_i || RATE_LIMIT
    end

    def enqueue_asset(account, args)
      begin
        if can_enqueue_job?
          BaseRedis.incr_key(ENQUEUED_JOBS_COUNT_KEY % {shard: @shard_name})
          SidekiqWorker.enqueue(AssetActivity::MigrationWorker, args)
          BaseRedis.add_to_hash(LAST_ENQUEUED_ASSET_ENTITY_KEY, account.id, args[:asset_id])
        end
      rescue => e
        Rails.logger.error "Exception while enqueueing asset_id #{args[:asset_id]} of account_id #{account.id} for activity reporting migration : #{e} - #{e.backtrace[0..3].join("\n")}"
        BaseRedis.sadd(ENQUEUE_FAILED_ASSETS_KEY % {account_id: account.id}, args[:asset_id])
        add_to_failed_accounts(account.id)
      end
    end

    def can_enqueue_job?
      while((ajc = get_active_jobs_count) >= (mel = max_enqueue_limit))
        wait_time = BaseRedis.get_key(ENQUEUE_WAIT_TIME_KEY)&.to_i || WAIT_TIME_FOR_ENQUEUE
        Rails.logger.info "Pausing enqueuing assets for activity reporting migration for #{wait_time} seconds - Current Active jobs: #{ajc}, Max enqueue limit: #{mel}"
        sleep(wait_time)
        break if stop_migration?
      end
      true
    end

    def stop_migration?
      BaseRedis.get_key(MIGRATION_STOP_KEY)&.to_bool
    end

    def pause_time
      BaseRedis.get_key(NEXT_ASSET_WAIT_TIME_KEY)&.to_f || PAUSE_TIME_FOR_ENQUEUE
    end

    def get_active_jobs_count
      enqueued_jobs_count, completed_jobs_count = get_enqueued_and_completed_jobs_count
      enqueued_jobs_count - completed_jobs_count
    end

    def get_enqueued_and_completed_jobs_count
      pipelined_redis do |client|
        client.get(ENQUEUED_JOBS_COUNT_KEY % {shard: @shard_name})
        client.get(COMPLETED_JOBS_COUNT_KEY % {shard: @shard_name})
      end.map(&:to_i)
    end

    def pipelined_redis(&block)
      BaseRedis.connection.pipelined do |client|
        newrelic_begin_rescue do
          yield(client) if block_given?
        end
      end
    end

    def max_enqueue_limit
      BaseRedis.get_key(ENQUEUE_LIMIT_KEY)&.to_i || MAX_ENQUEUE_LIMIT
    end

    def add_to_failed_accounts(account_id)
      BaseRedis.sadd(ENQUEUE_FAILED_ACCOUNTS_KEY, account_id)
    end

    def skip_account?(account_id)
      BaseRedis.sismember?(COMPLETED_ACCOUNTS_KEY, account_id)
    end

    def print_account_status
      puts '------------- Account Status -------------'
      puts "Completed Accounts(#{@completed_account.count}) = #{@completed_account}"
      puts "Failed Accounts(#{@failed_account.count}) = #{@failed_account}"
      puts "Skipped Accounts(#{@skipped_account.count}) = #{@skipped_account}"
    end
  end
end

# args = {
#   method_name: "start_for_shard",
#   params: "shard_1"
# }
# args = {
#   method_name: "start_for_accounts",
#   params: [1]
# }
# args = {
#   method_name: "start_for_failed_accounts",
# }
# GlobalSidekiqWorker.enqueue(AssetActivity::EnqueueWorker, args)
