class Asset::DestroyCmdbConfigItems < BaseWorker
  sidekiq_options queue: :destroy_cmdb_config_items, retry: 2

  def perform(args)
    begin
      Current::MigrationQueue.enable_migration_queue!
      @account = Account.current
      user = User.find_by(id: args[:current_user_id])
      user.make_current if user
      Asset::BulkAssetDestroy.call(args[:asset_ids])
    rescue => e
      Rails.logger.error("DestroyCmdbConfigItems: Error: #{e.message} at #{e.backtrace}")
      NewRelic::Agent.notice_error(e, {account_id: @account.id })
      raise e
    ensure
      User.reset_current_user
    end
  end
end
