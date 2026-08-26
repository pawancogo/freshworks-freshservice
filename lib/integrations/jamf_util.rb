class Integrations::JamfUtil
	include Integrations::IntegrationErrors

	def create_webhooks_and_run_sync(installed_app)
		if installed_app.changes.present? || installed_app.configs[:sync_status].nil?
			run_jamf_sync(installed_app)
			remove_webhooks(installed_app)
			create_webhooks(installed_app)
		end
	end

	def run_jamf_sync(installed_app)
		SidekiqWorker.enqueue(JamfDeviceFetcher, { account_id: installed_app.account_id })
	end 

	def remove_webhooks(installed_app)
		Integrations::JamfConnector.new(installed_app).remove_webhooks
	end

	def create_webhooks(installed_app)
		Integrations::JamfConnector.new(installed_app).create_webhooks
	end

	def check_authenticity(installed_app)
		if installed_app.new_record? || credentials_changed?(installed_app)
    reset_auth_token_key(installed_app)
			response = Integrations::JamfConnector.new(installed_app).check_jamf_status
			unless response[:status] == 200
				error = I18n.t("integrations.jamf.error_messages.#{response[:error].to_s}")
				raise JamfError.new(error)
			end
		end
	end

	def credentials_changed?(installed_app)
		old_config = installed_app.changes["configs"][0]["inputs"]
		new_config = installed_app.changes["configs"][1]["inputs"]
		(old_config["domain"] != new_config["domain"]) || (old_config["username"] != new_config["username"]) || (old_config["password"] != new_config["password"])
	end

  def reset_auth_token_key(installed_app)
    key = Itil::RedisKeys::JAMF_AUTH_TOKEN % {account_id: installed_app.account_id}
    BaseRedis.remove_key(key)
  end
end