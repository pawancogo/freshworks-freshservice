class AccountConfigurationsController < Admin::AdminController
  before_action :log_and_store_cname_params, only: [:update]

	def update
		account_configuration = current_account.account_configuration
		if(account_configuration.update(params[:account_configuration]))
			flash[:notice] = I18n.t('success_msg')
		else
			flash[:error] = I18n.t('failure_msg')
		end		

		redirect_back_or_default account_url
  end

  private

  def log_and_store_cname_params
    Rails.logger.info("All params from account_configurations_controller #{action_name}: #{params['account_configuration']}")
    key = Redis::RedisKeys.key(:account_configurations_controller_params, action_name)
    BaseRedis.sadd(key, params[:account_configuration]&.keys)
  end

  private

	def accessible_permit_keys
		[
		contact_info: [:first_name, :last_name, :email, :phone],
		billing_emails: [:invoice_emails, invoice_emails: []]
		]
	end

	def permit_cname
		:account_configuration
	end

	def allowed_permit_action?
		[:update].include?(action_name.to_sym)
	end
end