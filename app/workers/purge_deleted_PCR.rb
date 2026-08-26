# frozen_string_literal: true

class PurgeDeletedPcr < MigrationTemplates::TenantJobExecutor
  PCR_ASSOCIATIONS = %w(notes attachments all_itil_tasks)

  PCR = %w(problems itil_changes releases)

  class << self
    def conditions_for_tenant_scoper(args)
      time_zones = Timezone::Constants::UTC[args[:current_hour].to_s]
      skip_purge_accounts = BaseRedis.smembers(Redis::RedisKeys::SKIP_PURGE_ACCOUNT_IDS)
      skip_purge_accounts = '' if skip_purge_accounts.empty?
      conditions_string = ""
      values = []
      if time_zones.present?
        conditions_string += "time_zone IN (?)"
        values << time_zones
      end
      if skip_purge_accounts.present?
        conditions_string += " AND " if conditions_string.present?
        conditions_string += "id NOT IN (?)"
        values << skip_purge_accounts
      end
      conditions_string.present? ? { conditions: [conditions_string, *values] } : {}
    end

    def process_per_tenant(account, args)
      begin
        PCR.each do |pcr_category|
          purge_pcr(args[:shard_name], account, pcr_category)
        end
      rescue InfraAlertProcessor::DbBottleneckError
        NewRelic::Agent.notice_error(InfraAlertProcessor::DbBottleneckError, description: "Skipping PCR purge for Shard - #{args[:shard_name]} due to db replication lag ")
      end
      args
    end

    private

    def purge_pcr(shard_name, account, pcr_category)
      date = (Date.today - 6.months).to_s
      account.safe_send(pcr_category).where('deleted = true AND updated_at < (?)', date).find_in_batches(batch_size: 50) do |items|
        raise InfraAlertProcessor::DbBottleneckError if InfraAlertProcessor::ProcessRdsAlert.having_bottleneck?(shard_name)
        items.each do |item|
          delete_item(item)
        end
        sleep(3)
      end
    end

    def delete_item(item)
      begin
        delete_associations(item)
        item.destroy!
      rescue => e
        Rails.logger.info "Exception on #{item.class.name} Purge :: Shard Name - #{shard_name} Account ID - #{account.id} :: #{item.class.name} ID - #{item.id} :: Exception Message - #{e.message}"
        NewRelic::Agent.notice_error(e, description: "Exception on #{item.class.name} Purge :: Shard Name - #{shard_name} Account ID - #{account.id} :: #{item.class.name} ID - #{item.id} :: Exception Message - #{e.message}")
      end
    end

    def delete_associations(item)
      PCR_ASSOCIATIONS.each do |association|
        item.send(association).find_each(batch_size: 50) do |association_object|
          association_object.destroy
        end
      end
    end
  end
end
