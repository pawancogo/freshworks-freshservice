class JamfDeviceFetcher < BaseWorker
	sidekiq_options queue: :jamf_device_updater
	include Redis::IntegrationsRedis

	def perform(args)
		account = Account.current
		installed_app = account.installed_app_data(Integrations::Constants::APP_NAMES[:jamf])
		jamf_connector = Integrations::JamfConnector.new(installed_app)
		jamf_key = Redis::RedisKeys.key(:jamf_queue, account.id)
		installed_app.configs[:sync_status] = :progress
		installed_app.save
		set_integ_redis_key(jamf_key, 0)
		[Integrations::JamfConnector::JAMF_TYPES[:computers], Integrations::JamfConnector::JAMF_TYPES[:mobile_devices]].each do |type|
			devices = jamf_connector.fetch_devices(type)
			update_count = (devices.blank? ? 0 : (devices.size/25.0).ceil)
			increment_integ_redis(jamf_key, update_count)
			unless devices.is_a?(Array)
				installed_app.configs[:sync_status] = :error
				installed_app.configs[:error] = :default
				installed_app.save
				return
			end
			devices.in_groups_of(25, false) do |device_group|
				SidekiqWorker.enqueue(JamfDeviceUpdater, { account_id: account.id, devices: device_group, type: type, bulk_update: true})
			end
		end
	end

end