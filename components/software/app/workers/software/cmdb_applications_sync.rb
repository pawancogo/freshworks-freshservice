# frozen_string_literal: true
class Software::CmdbApplicationsSync < BaseWorker
  sidekiq_options queue: :cmdb_applications_sync, retry: 2

  def perform(args)
    begin
      Cmdb::Application.where(is_synced_to_central: false).includes(:sources).find_in_batches(batch_size: 300) do |applications|
        app_ids = applications.map(&:id)
        sync_updated_apps_to_central(applications)
        ActiveRecord::Base.execute("UPDATE cmdb_applications SET is_synced_to_central = true WHERE account_id = #{Account.current.id} AND id in (#{app_ids.join(',')})")
      end
      BaseRedis.srem(Itil::RedisKeys::CMDB_APP_SYNC_ACCOUNTS, Account.current.id.to_s)
    rescue => e
      Rails.logger.error("CmdbApplicationsSync: Error: Failed while syncing for account :  #{account_id} - #{e.message} at #{e.backtrace.first}")
      NewRelic::Agent.notice_error(e)
      raise e
    end
  end

  private

  def sync_updated_apps_to_central(applications)
    applications.each do |application|
      application.update_installations_count(false)
      application.send(:push_to_central_v2)
    end
  end
end
