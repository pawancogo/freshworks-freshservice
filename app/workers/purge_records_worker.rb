# frozen_string_literal: true

# PurgeRecordsWorker is a config-driven worker for purging records based on configurable conditions.
#
# This worker reads configuration from config/purge_records.yml and purges
# records matching the purge_condition that are older than the retention period.
#
# Structure follows the same pattern as PurgeDeletedPcr - all logic in one file.
#
# Execution flow:
#   1. MigrationTemplates → process_per_tenant (for each account in shard)
#   2. before_purge - builds scoper, condition, retention_date
#   3. purge_records - reads from replica, deletes on primary with sleep between batches
#
# Usage:
#   MigrationTemplates.process('job_for_all_shards', {
#     klass: 'PurgeRecordsWorker',
#     model: 'itil_tasks',
#     model_config: { scope_method: 'itil_tasks', ... },
#     set_queue: :purge_tasks,
#     retry: 0,
#     current_hour: Time.current.hour,
#     raise_exception: true
#   })
#
# Extensibility:
#   Create a worker that extends PurgeRecordsWorker and override before_purge.
#
class PurgeRecordsWorker < MigrationTemplates::TenantJobExecutor
  class << self
    def conditions_for_tenant_scoper(args)
      time_zones = Timezone::Constants::UTC[args[:current_hour].to_s]
      skip_purge_accounts = BaseRedis.smembers(Redis::RedisKeys::SKIP_PURGE_ACCOUNT_IDS)
      skip_purge_accounts = '' if skip_purge_accounts.empty?

      conditions_string = ''
      values = []

      if time_zones.present?
        conditions_string += 'time_zone IN (?)'
        values << time_zones
      end

      if skip_purge_accounts.present?
        conditions_string += ' AND ' if conditions_string.present?
        conditions_string += 'id NOT IN (?)'
        values << skip_purge_accounts
      end

      conditions_string.present? ? { conditions: [conditions_string, *values] } : {}
    end

    def process_per_tenant(account, args)
      model_config = args[:model_config].with_indifferent_access
      shard_name = args[:shard_name]
      model_key = args[:model]

      return args if model_config[:enabled] == false

      begin
        ActsAsTenant.current_tenant = account if model_config[:requires_acts_as_tenant]
        purge_context = before_purge(account, args, model_config)
        purge_records(shard_name, account, purge_context, model_config)
      rescue InfraAlertProcessor::DbBottleneckError
        NewRelic::Agent.notice_error(
          InfraAlertProcessor::DbBottleneckError,
          description: "Skipping #{model_key} purge for Shard - #{shard_name} due to db replication lag"
        )
      ensure
        ActsAsTenant.current_tenant = nil if model_config[:requires_acts_as_tenant]
      end

      args
    end

    # Override in subclass to customize scoper, purge_condition, or retention_date
    def before_purge(account, _args, model_config)
      {
        scoper: build_scoper(account, model_config),
        purge_condition: model_config[:purge_condition],
        retention_date: calculate_retention_date(model_config)
      }
    end

    private

    def build_scoper(account, model_config)
      scope_method = model_config[:scope_method].to_sym
      purge_scope = model_config[:purge_scope]

      scoper = account.safe_send(scope_method)
      purge_scope.present? ? scoper.safe_send(purge_scope.to_sym) : scoper
    end

    def purge_records(shard_name, account, purge_context, model_config)
      scoper = purge_context[:scoper]
      purge_condition = purge_context[:purge_condition]
      retention_date = purge_context[:retention_date]

      batch_size = model_config[:batch_size]
      delay_between_batches = model_config[:delay_between_batches]
      associations = model_config[:associations] || []

      retention_column = model_config[:retention_column]
      query_scope = scoper.where("#{purge_condition} AND #{retention_column} < (?)", retention_date)
      query_scope = query_scope.includes(*associations.map(&:to_sym)) if associations.present?

      Sharding.run_on_replica do
        query_scope.find_in_batches(batch_size: batch_size) do |items|
          raise InfraAlertProcessor::DbBottleneckError if InfraAlertProcessor::ProcessRdsAlert.having_bottleneck?(shard_name)
          items.each do |item|
            Sharding.run_on_primary do
              delete_item(item, associations, shard_name, account, batch_size)
            end
          end
          sleep(delay_between_batches)
        end
      end
    end

    def calculate_retention_date(model_config)
      retention_days = model_config[:retention_days].to_i
      retention_months = model_config[:retention_months].to_i

      retention_time = calculate_retention_time(retention_days, retention_months)
      # Use beginning of day for consistent boundary behavior
      retention_time.beginning_of_day.to_s
    end

    def calculate_retention_time(retention_days, retention_months)
      if retention_days.positive?
        retention_days.days.ago
      elsif retention_months.positive?
        retention_months.months.ago
      end
    end

    def delete_item(item, associations, shard_name, account, batch_size)
      delete_associations(item, associations, batch_size) if associations.present?
      if item.respond_to?(:permanent_delete!)
        item.permanent_delete!
      else
        item.destroy!
      end
    rescue StandardError => e
      Rails.logger.info "Exception on #{item.class.name} Purge :: Shard Name - #{shard_name} " \
                        "Account ID - #{account.id} :: #{item.class.name} ID - #{item.id} :: " \
                        "Exception Message - #{e.message}"
      NewRelic::Agent.notice_error(e, description: "Exception on #{item.class.name} Purge :: " \
                                                   "Shard Name - #{shard_name} Account ID - #{account.id} :: " \
                                                   "#{item.class.name} ID - #{item.id}")
    end

    def delete_associations(item, associations, batch_size)
      associations.each do |association|
        association_obj = item.safe_send(association)
        next unless association_obj

        if association_obj.respond_to?(:find_each)
          association_obj.find_each(batch_size: batch_size, &:destroy)
        else
          association_obj.destroy
        end
      end
    end
  end
end
