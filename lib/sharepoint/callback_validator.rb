
module Sharepoint
  class CallbackValidator
    include ActiveModel::Validations
    def initialize(params)
      @tenant_id = params[:tenant_id]
      @query_params = params[:query_params]
      @account = Account.current
    end

    validate :token_callback_error
    validate :already_installed?

    def token_callback_error
      return unless @query_params[:error]
      error = @query_params[:error].in?(['consent_required']) ? @query_params[:error] : 'auth_failed'
      errors.add(:base, "sharepoint.#{error}")
    end

    def already_installed?
      return unless @account.sharepoint_integration
      errors.add(:base, 'sharepoint.already_installed')
    end
  end
end
