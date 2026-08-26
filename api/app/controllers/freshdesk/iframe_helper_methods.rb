# frozen_string_literal: true
module Freshdesk::IframeHelperMethods
  extend ActiveSupport::Concern

  included do
    before_action :allow_iframe_requests, if: :freshdesk_iframe?
  end

  private

  def freshdesk_iframe?
    params['page_type'].present? && params['page_type'].eql?('freshdesk') && params['Authorization'].present?
  end


  def set_locale
    return super unless freshdesk_iframe?
    I18n.locale = Language.by_code(@auth_params['locale']).present? ? @auth_params['locale'] : I18n.default_locale
  end

  def current_user
    if freshdesk_iframe?
      return @current_user if defined?(@current_user) && @current_user.present?
      verify_auth
      if defined?(@auth_params)
        user_email = @auth_params['email']
        @current_user = (AuthHelper.get_user_by_username(user_email) || User.get_user_with_email(user_email)).make_current
      end
    else
      super
    end
  end

  def verify_auth
    auth_key = AuthHelper.check_jwt_format(params['Authorization'])
    jwt_valid = AuthHelper.validate_service_token(auth_key) if auth_key.present?
    if jwt_valid
      @auth_params = JWT.decode(auth_key, AuthHelper.get_service_secret('freshdesk'))[0]
      Time.zone = @auth_params['timezone'] || ApiConstants::UTC
    else
      @current_user = current_account.system_user_from_cache.make_current
      User.current = @current_user
      if controller_path.eql?('support/catalog/items')
        render json: { access_denied: true }
      else
        render_response(payload: { access_denied: true }) and return
      end
    end
  end
end
