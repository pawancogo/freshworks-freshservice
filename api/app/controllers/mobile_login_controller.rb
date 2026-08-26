# frozen_string_literal: true
class MobileLoginController < ApiApplicationController
  include Redis::RedisKeys
  include SsoUtil

  MOBILE_PKCE_AUTH_KEYS = %w[id access_token].freeze

  skip_before_action :before_load_object, :load_object, :after_load_object
  skip_before_action :check_privilege, only: [:login_auth_token, :logout]
  skip_before_action :set_current_account, only: [:login_auth_token]

  def login_auth_token
    return unless set_current_account_for_login
    return unless validate_mobile_auth_params
    user = find_user_by_freshid_uuid
    return unless validate_user(user)
    expires_in_from_access_token = get_expires_in_from_access_token(params[:access_token])
    return if expires_in_from_access_token.blank?
    return unless handle_mobile_persistent_token(user, expires_in_from_access_token)
    create_user_session_for_mobile_pkce_login(user)
  end

  def logout
    mobile_auth_failure('User not logged in or already logged out') and return if current_user.nil?
    user_update_obj = UserUpdateService.new({ user_params: { mobile_persistent_token: nil }, user_id: current_user.id }).call
    mobile_auth_failure('Logout failed') and return if user_update_obj.nil?
    render_view(MobileLoginBlueprint, {}, 200)
  end

  private

  def set_current_account_for_login
    if Account.current
      @current_account = Account.current
    else
      current_account.make_current
    end
    return true if current_account.present?
    mobile_auth_failure('Account is not in freshid v2')
    false
  end

  def validate_mobile_auth_params
    return true if MOBILE_PKCE_AUTH_KEYS.all? { |key| params[key].present? } && AuthHelper.validate_mobile_access_token(params[:access_token], params[:id])
    mobile_auth_failure('Invalid parameters or access token in request')
    false
  end

  def find_user_by_freshid_uuid
    current_account.users.find { |user| user && user.freshid_uuid == params[:id] }
  end

  def validate_user(user)
    return true if user && user.valid_user?
    mobile_auth_failure('User not found')
    false
  end

  def get_expires_in_from_access_token(access_token)
    headers_hash = AuthHelper.get_decoded_jwt_token(access_token)
    decoded_payload = AuthHelper.validate_fid_oauth_token(access_token, headers_hash)
    if decoded_payload.nil?
      mobile_auth_failure('Invalid access token')
      return nil
    end
    expires_in = decoded_payload[0]['exp']
    if expires_in.nil?
      mobile_auth_failure('access token expiry not found')
      return nil
    end
    return expires_in
  end

  def handle_mobile_persistent_token(user, expires_in_from_access_token)
    if user.mobile_persistent_token.present?
      expires_in = get_expires_in_from_mobile_persistent_token(user)
      return true if expires_in_from_access_token <= expires_in
    end
    return true if create_and_save_mobile_persistent_token(user, expires_in_from_access_token)
    mobile_auth_failure('User not saved')
    false
  end

  def get_expires_in_from_mobile_persistent_token(user)
    user.mobile_persistent_token.split(':')[1].to_i
  end

  def create_and_save_mobile_persistent_token(user, expires_in)
    unique_id = SecureRandom.uuid
    mobile_persistent_token = "#{unique_id}:#{expires_in}"
    user_update_obj = UserUpdateService.new({ user_params: { mobile_persistent_token: mobile_persistent_token }, user_id: user.id }).call
    return user_update_obj.present?
  end

  def create_user_session_for_mobile_pkce_login(user)
    @user_session = current_account.user_sessions.new(user)
    @user_session.web_session = true
    if @user_session.save
      @current_user_session = @user_session
      @current_user = @user_session.record
      perform_after_login
      update_show_omnibar_flag(user) if current_account.freshid_phase3_enabled?
      set_freshid_session_info_in_session
      mobile_auth_success(@current_user)
    else
      mobile_auth_failure('Session creation failed')
    end
  end

  def mobile_auth_success(user)
    render_view(MobileLoginBlueprint, user.mobile_auth_response, 200, view: :login_success)
  end

  def mobile_auth_failure(message)
    Rails.logger.error "Mobile Auth Failure: #{message}"
    render_request_error(:user_unauthorized_access, :unauthorized)
  end

  def set_freshid_session_info_in_session
    session[:_fid_state] = params[:session_state]
    session[:_fid_token] = params[:session_token]
  end

  def perform_after_login
    remove_old_filters
    set_domain_cookie
    add_agent_to_round_robin
  end

  def remove_old_filters
    session_id = session[:session_id]
    remove_tickets_redis_key(HELPDESK_TICKET_FILTERS % { account_id: current_account.id, user_id: current_user.id, session_id: session_id })
  end

  def set_domain_cookie
    cookies[:helpdesk_url] = { value: current_portal.host, domain: AppConfig['base_domain'][Rails.env] } if current_portal
    cookies['fw-session-id'] = { value: params[:session_token], httponly: false, secure: false }
  end

  def update_show_omnibar_flag(user)
    return unless current_portal
    Freshid::V2::Models::User.new(id: user.freshid_uuid).update({}, current_account.organisation_domain, false, {account_identifier: current_account.freshid_account_id.to_s, show_in_omnibar: current_portal.main_portal})
  end
end
