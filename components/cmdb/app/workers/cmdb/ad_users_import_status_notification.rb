class Cmdb::AdUsersImportStatusNotification < BaseWorker
	sidekiq_options queue: :ad_users_import_status

	def perform(args)
		Cmdb::Client::StatusDelivery.new(Account.current,args[:probe_id]).deliver_ad_sync_status
	end
end
