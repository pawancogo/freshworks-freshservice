module Phone::ConfigHelper
	def freshcaller_linked?
		freshcaller_account.present?
	end
	def freshcaller_agent_enabled?
		User.current && User.current.agent? && freshcaller_linked? && freshcaller_account.user_credentials.where(user_id: User.current.id).exists?
	end

	def freshcaller_config
		freshcaller_account.configs
	end
	def freshcaller_account
		@fc_account ||= Account.current.installed_app_data(Integrations::Constants::HIDDEN_APPS[:freshcaller])
    end
end