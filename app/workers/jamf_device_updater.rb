class JamfDeviceUpdater < BaseWorker
	sidekiq_options queue: :jamf_device_updater
	include Redis::IntegrationsRedis

	def perform(args)
		account = Account.current
		installed_app = account.installed_app_data(Integrations::Constants::APP_NAMES[:jamf])
		jamf_connector = Integrations::JamfConnector.new(installed_app)
		jamf_key = Redis::RedisKeys.key(:jamf_queue, account.id)
		devices = args[:devices]
		type = args[:type]
		devices.each do |device|
			jamf_connector.update_device(type, device)
		end
		if args[:bulk_update]
			count = decrement_integ_redis(jamf_key)
			if count == 0
				installed_app.configs[:sync_status] = :done
				installed_app.save
			end
		end
	end

end