class Import::ImportStatusWorker < BaseWorker
	
	sidekiq_options queue: :import_status_worker

	include Import::Constants
	include Import::Servicenow::CommonFunctions

	def perform(params)
		FsLogger.set_job_id(jid)
		current_account = Account.current
		if params[:source].to_sym == :servicenow
			if servicenow_import_completed?(current_account.id)
				remove_servicenow_keys(current_account.id)
				admin_user = AdminUser.find(params[:current_user_id])
				send_status_mail(params)
				BaseRedis::SpamWatcher.hdel(Import::Constants::IMPORT_SET,current_account.id)
				delete_fiter_params current_account.id
				import_hash = BaseRedis::SpamWatcher.get_full_hash(Import::Constants.import_status_hash)
				data = {source: params[:source],import_date: Time.now.to_s,pod: PodConfig["CURRENT_POD"]}
				track_import_in_heap(current_account, admin_user, data.merge(import_hash).compact)
			else
				SidekiqWorker.enqueue_at(10.minutes.from_now, Import::ImportStatusWorker, { :account_id => current_account.id, :current_user_id => params[:current_user_id], :source => params[:source] })
			end
		end
	end

	def servicenow_import_completed?(account_id)
		queues = ["servicenow_attachment_import","servicenow_import"]
		return check_all_queues_size_zero?(queues,account_id)
	end

	def check_all_queues_size_zero?(queues,account_id)
		queues.each do |q|
			job_count = queue_size(q,account_id)
			return false if job_count != 0
		end
		return true
	end

	def send_status_mail(params)
		Admin::DataImportMailer.freshservice_import_summary({ :user => AdminUser.find(params[:current_user_id]),
			:domain => Account.current.full_domain,                                              
			:source => params[:source],
			:status => :Finished}).deliver_custom
	end
end