# frozen_string_literal: true
module Freshdesk::IncidentHelperMethods
  include Itil::ServiceAuth

  def set_time_zone
    Time.zone = ApiConstants::UTC
  end

  def set_locale # todo needs to be removed after ember
    user_locale = request.headers['Accept-Language']
    I18n.locale = Language.by_code(user_locale).present? ? user_locale : I18n.default_locale
  end

  def set_user_from_jwt
    head :unauthorized and return nil if request.headers['Authorization'].blank?
    auth = AuthHelper.check_jwt_format(request.headers['Authorization'])
    jwt_valid = AuthHelper.validate_service_token(auth) if auth.present?
    render_error_and_return(:unauthorized_error, 401) unless jwt_valid && verify_domain
    if (request.headers['run-as-user']).present?
      @current_user = AuthHelper.get_user_by_username(request.headers['run-as-user']) || User.get_user_with_email(request.headers['run-as-user'])
    else
      @current_user = current_account.system_user_from_cache
    end
    return @current_user
  end

  def associate_fd_ticket
    @item.integrated_resources.new(
      remote_integratable_id: params[cname][:fd_ticket_id],
      installed_application_id: current_account.freshdesk_account.id
    )
  end

  def verify_domain
    begin
      payload = JSON.parse(jwt_decode64(request.headers['Authorization'].split('.')[1]))
      allowed_domains = [
        Account.current.full_domain,
        Account.current.main_portal_from_cache.portal_url
      ]
      allowed_domains.include?(payload['domain'])
    rescue StandardError
      false
    end
  end
end
