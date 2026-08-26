class Itil::Integrations::JamfHandler < Struct.new(:params,:current_account,:installed_app)
	include Integrations::Constants

	def notify
		begin
			type = (params['webhook']['name'] == "FS_DEV_UPDATE" ? Integrations::JamfConnector::JAMF_TYPES[:mobile_devices] : Integrations::JamfConnector::JAMF_TYPES[:computers])
			devices = [{"id": params['event']['jssID']}.stringify_keys]
			SidekiqWorker.enqueue(JamfDeviceUpdater, { account_id: current_account.id, devices: devices, type: type, bulk_update: false})
		rescue => e
			Rails.logger.info "Error  :::::::::::::: #{e}"
			NewRelic::Agent.notice_error(e, {:response_data => params})
		end
	end
end