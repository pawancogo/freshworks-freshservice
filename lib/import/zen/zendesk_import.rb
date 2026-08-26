class Import::Zen::ZendeskImport < BaseWorker
	sidekiq_options queue: :zendesk_import
	def perform(zen_params)
		Current::MigrationQueue.enable_migration_queue!
		FsLogger.set_job_id(jid)
		RequestStore.write(:import_id, Admin::DataImport.admin_imports.first&.id)
		BaseRedis::SpamWatcher.set_key_with_expiry("#{zen_params[:account_id]}-",24.hours,"true")
		Import::Zen::Start.new(zen_params).perform
		BaseRedis::SpamWatcher.remove_key("#{zen_params[:account_id]}-")
	end
end
