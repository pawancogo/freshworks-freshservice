# frozen_string_literal: true
class Software::ApplicationsSyncToCentral < BaseWorker
  sidekiq_options queue: :cmdb_applications_sync, retry: 2

  def perform(args)
    begin
      accounts_to_be_synced = BaseRedis.smembers(Itil::RedisKeys::CMDB_APP_SYNC_ACCOUNTS)
      accounts_to_be_synced&.each do |account_id|
        if ShardMapping.lookup_with_account_id(account_id)&.ok?
          SidekiqWorker.enqueue(Software::CmdbApplicationsSync, { account_id: account_id.to_i })
        else
          BaseRedis.srem(Itil::RedisKeys::CMDB_APP_SYNC_ACCOUNTS, account_id)
        end
      end
      Rails.logger.info("ApplicationsSyncToCentral: sync initiated for accounts : #{accounts_to_be_synced.inspect}")
    rescue => e
      Rails.logger.error("ApplicationsSyncToCentral: Error: Failed while enqueuing account for sync - #{e.message} at #{e.backtrace.first}")
      NewRelic::Agent.notice_error(e)
      raise e
    end
  end
end
