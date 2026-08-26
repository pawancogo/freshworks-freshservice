class Cmdb::Client::StatusDelivery
	include Itil::OthersRedis

	def initialize(account,probe_id)
		@current_account = account
		@probe = Itil::Probe.find(probe_id)
	end

	def deliver_ad_sync_status
		@status_key = Itil::RedisKeys::AD_USER_SYNC_STATUS % {:account_id => @current_account.id, :probe_id => @probe.id}
		@errors_key = Itil::RedisKeys::AD_USER_SYNC_ERRORS % {:account_id => @current_account.id, :probe_id => @probe.id}
		@status = import_status
		@probe_manager = @probe.user
		if notify_status?
			error_str = $redis_others.get(@errors_key)
			error_hash = JSON.parse(error_str) if error_str
			av = ActionView::Base.with_empty_template_cache.new(ActionView::LookupContext.new(ActionController::Base.view_paths), {}, nil)
			attachment_html = av.render(
				partial: 'cmdb/probe_mailer/ad_user_sync_status_attachment.html.erb',
				locals: { errors:  error_hash}) if error_hash
			file_path = "ad_user_sync_status/#{@current_account.id}/ad_user_sync_status_#{@probe.id}.html" if attachment_html
			CloudAdapter::Storage.store(file_path, attachment_html, S3_CONFIG[:itil_bucket]) if attachment_html
			Cmdb::ProbeMailer.ad_user_sync_status(account: @current_account, user: @probe_manager,
				 attachment: file_path, status: @status, probe: @probe).deliver_custom
			
			CloudAdapter::Storage.delete(file_path, S3_CONFIG[:itil_bucket]) if attachment_html
		end
	ensure
		update_probe if users_count > 0
		remove_redis_keys
	end

	private
		def remove_redis_keys
			managers_key = Itil::RedisKeys::AD_USERS % {:account_id => @current_account.id, :probe_id => @probe.id}
			[@status_key,@errors_key,@notification_key,managers_key].each {|k| $redis_others.del(k)}
		end

		def import_status
			status_hash = get_others_hash_keys(@status_key)
			{:added => status_hash['added'] || '0',
			 :updated => status_hash['updated'] || '0',
			 :failed => status_hash['failed'] || '0'
			}
		end

		def users_count
			@status[:added].to_i+@status[:updated].to_i+@status[:failed].to_i
		end

		def notify_status?
			@notification_key = Itil::RedisKeys::NOTIFY_AD_USER_SYNC % {:account_id => @current_account.id, :probe_id => @probe.id}
			(!@status.blank? && users_count > 0 && @probe_manager && $redis_others.get(@notification_key)) && (!@probe.users_imported || (@status[:failed] && @status[:failed].to_i > 0))
		end

		def update_probe
			unless @probe.users_imported
				@probe.users_imported = true
				@probe.save!
			end
		end
end
