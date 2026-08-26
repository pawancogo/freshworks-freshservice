class FreshidController < ApplicationController
  include Freshid::CallbackMethods
  include Freshid::ControllerMethods
  include Redis::RedisKeys
  include Redis::TicketsRedis

  FLASH_PERMANENT_LOGIN_ERROR = 'activerecord.errors.messages.permanent_login_error'
  FLASH_TEMPORARY_LOGIN_ERROR = 'activerecord.errors.messages.temporary_login_error'
  FLASH_USER_NOT_EXIST  = 'flash.general.access_denied'
  USER_LOGIN_REQUIRED   = 'user_login_is_required'

  MOBILE_PKCE_AUTH_KEYS = %w[id access_token expires_in].freeze
  HOME_FEATURES = [:open_solutions, :anonymous_tickets, :signup_link].freeze
  skip_before_action :check_suspended_account, raise: false
  skip_before_action :check_privilege, :verify_authenticity_token, :check_account_state, :redirect_to_workspace_selection
  skip_before_action :set_current_account, :redactor_form_builder, :set_time_zone, :check_day_pass_usage,
                     :set_locale, only: :event_callback, raise: false
  before_action :redirect_to_portal, only: :authorize_callback
  before_action :store_web_request_info, only: :authorize_callback
  before_action :check_sso_account_configuration, only: :migrate_sso_account

  def authorize_callback
    if params[:error].present? && params[:error_description].eql?(USER_LOGIN_REQUIRED) && !auth_flag_set?(params[:fl], :mobile_login_flow) && !session.delete(:initiate_login)
      redirect_params = {logged_out: true} if invalid?
      redirect_to support_home_path(params: redirect_params || {}) and return
    end
    if current_account.freshid_org_v2_enabled? || (current_account.freshid_v2_sso_migration? && params[:testing_sso].present?)
      # Fid expects same kind of callback url that is hit during login
      if current_account.freshid_v2_sso_migration?
        redirect_uri = "#{freshid_authorize_callback_url(host: current_account.full_domain, protocol: ((Rails.env.development? || Rails.env.test?) ? 'http' : 'https'))}?testing_sso=true&hd=#{current_portal.host}" if current_portal.entrypoint_id.present?
        redirect_uri ||= freshid_authorize_callback_url(host: current_account.full_domain, params: {testing_sso: true, hd: params[:hd]}, protocol: ((Rails.env.development? || Rails.env.test?) ? 'http' : 'https'))
        response = fetch_user_by_code_sso_migration(current_account.organisation_domain, params[:code], redirect_uri)
      else
        response = Freshid::V2::LoginUtil.fetch_user_by_code(current_account.organisation_domain, params[:code], generate_authorize_callback_url(nil, params[:fl], params[:hd]), current_account)
      end
      user = response.present? ? response[:user] : nil
      # Freshworks support agent is only allowed via google auth.
      if Account.current.er_fw_support_mode? && user&.agent&.agent_type == 'fs_support' && !freshid_google_login?(response[:access_token])
        active = active_freshworks_support_and_agent_access?
        redirection_url = active ? "https://#{current_account.organisation_domain}/login/support" : support_login_path
        flash_error_message = active ? nil : 'agent or freshworks support is not active'
        freshid_auth_failure_redirect_back(flash_error_message , redirection_url) && return
      end
      if !auth_flag_set?(params[:fl], :mobile_login_flow) && response.present? && !current_account.freshid_v2_sso_migration?
        jwt_data = JWT.decode(response[:access_token], '', false).first
        current_entrypoint_id = current_portal.entrypoint_id || ""
          unless jwt_data["auth_entry_ids"].present? && jwt_data["auth_entry_ids"].each.with_object("entry_id").map(&:[]).flatten.uniq.include?(current_entrypoint_id)
            ## To check if default sso is present, if yes then redirect to generate_default_sso present
            redirect_to generate_default_sso_url and return if current_portal&.default_sso_url.present?
            return authenticate_with_freshid(true, true)
          end
      end
    else
      user = fetch_user_by_code(params[:code], generate_authorize_callback_url(nil, params[:fl], params[:hd]), current_account)
    end

    return if handle_mobile_authorization(user)

    if params[:testing_sso].present? && current_account.freshid_v2_sso_migration?
      unless logged_in_via_sso?(response[:access_token])
        flash[:notice] = I18n.t('admin.security.index.login_mismatch_error')
        redirect_url = (current_portal.main_portal ? admin_security_index_url(host: current_account.full_url) : edit_itil_multiple_portal_url(id: current_portal.id, host: current_account.full_url, toast: 'admin.security.index.login_mismatch_error'))
        redirect_to(Freshid::V2::UrlGenerator.freshid_logout(redirect_url, current_portal.get_cname_logout_hd, current_portal.check_post_logout_redirect_flag)) and return
      end
      if current_portal.main_portal
        current_account.add_freshid_v2_sso_migration_details(:test_completed, true)
      else
        data = {migration_status: {status: Portal::MIGRATION_STATUS_MAP[:verified], test_completed: true}}
        current_portal.update_column(:preferences, current_portal.preferences.merge(data))
        current_portal.clear_portal_specific_cache(current_portal.main_portal, current_portal.account, current_portal.portal_url)
      end
      BaseRedis.set_key(Redis::RedisKeys.key(:freshid_v2_test_completed, current_account.organisation.domain), true) if (current_account.msp_enabled? || current_account.multi_account_msp_enabled?) && current_account.get_config_mismatch_count_for_portals.eql?(0)
      main_portal = current_portal.main_portal
      redirect_to(Freshid::V2::UrlGenerator.freshid_logout(config_success_public_fid_migration_index_url(host: current_account.full_url, params: {main_portal: main_portal, portal_id: current_portal.id}), current_portal.get_cname_logout_hd, current_portal.check_post_logout_redirect_flag)) and return
    end

    if current_account.freshid_org_v2_enabled?
      freshid_auth_failure_redirect_back(nil, support_login_path(params: {fl: params[:fl]})) and return if user.nil?
    else
      freshid_auth_failure_redirect_back(nil, support_login_path(params: {fl: params[:fl]})) and return if user.nil? || !user&.valid_user?
    end if auth_flag_set?(params[:fl], :authorize_flow)

    freshid_auth_failure_redirect_back(FLASH_USER_NOT_EXIST, support_home_path(params: {login_error: true})) and return if user.nil?
    freshid_auth_failure_redirect_back(FLASH_TEMPORARY_LOGIN_ERROR, support_home_path(params: {login_error: true}), true) and return if user.temporary_blocked?
    freshid_auth_failure_redirect_back(FLASH_PERMANENT_LOGIN_ERROR, support_home_path(params: {login_error: true}), true) and return if !user.valid_user?
    redirect_to Freshid::V2::UrlGenerator.freshid_logout(support_home_url, current_portal.get_cname_logout_hd, current_portal.check_post_logout_redirect_flag) and return if !user.allow_to_login?(current_portal) && current_account.freshid_org_v2_enabled? && !is_native_mobile?

    activate_user user
    if current_account.freshid_org_v2_enabled?
      update_show_omnibar_flag(user) if current_account.freshid_phase3_enabled?
      remove_suppress_target_portal_flag
      store_freshid_tokens(user, response)
      set_freshid_session_info_in_session
      set_freshid_session_info_in_cookie if current_account.er_server_side_session_mgmt?
    end
    flash[:notice] = nil
    handle_server_side_session_management(user) if current_account.er_server_side_session_mgmt?
    create_user_session user
  end

  def mobile_auth_token
    mobile_auth_failure('Account is not in freshid v2') and return unless current_account.freshid_org_v2_enabled?
    mobile_auth_failure('Invalid parameters') and return unless (MOBILE_PKCE_AUTH_KEYS - params&.keys).empty?
    is_valid_access_token = AuthHelper.validate_mobile_access_token(params[:access_token], params[:id])
    mobile_auth_failure('Invalid access token in request') and return unless is_valid_access_token
    user = current_account.users.find_by_freshid_uuid(params[:id])
    mobile_auth_failure('User not found') && return if user.nil? || !user.valid_user?
    Rails.logger.info "Mobile PKCE login user auth token :: user_present=#{user.present?} , user=#{user.try(:id)}, valid_user=#{user.try(:valid_user?)}, organisation domain:#{current_account.organisation_domain}"
    activate_user user
    create_user_session_for_mobile_pkce_login(user, {access_token: params[:access_token], refresh_token: params[:refresh_token], access_token_expires_in: params[:expires_in]})
  end

  def migrate_sso_account
    respond_to do |format|
      format.json do
        if !current_account.freshid_v2_silent_migration_in_progress? && current_account.freshid_v2_sso_migration_details[:test_completed]&.to_bool
          SidekiqWorker.enqueue(Freshid::V2::SsoMigration, migrate_account: true)
          render json: { success: true }
        else
          render json: { failure: true }
        end
      end
    end
  end

  private

    def active_freshworks_support_and_agent_access?
      current_account.freshworks_support&.active?
    end

    def set_freshid_session_info_in_session
      session[:_fid_state] = params[:session_state]
      session[:_fid_token] = params[:session_token]
    end

    def set_freshid_session_info_in_cookie
      cookies.signed[:_fid_state] = params[:session_state]
      cookies.signed[:_fid_token] = params[:session_token]
    end

    def handle_server_side_session_management(user)
      begin
        set_heimdall_cookie
        set_portal_authorization_cookie
        @current_user = user
      rescue => e
        Rails.logger.error "FRESHID SERVER SIDE SESSION MANAGEMENT :: Error :: #{e.message}"
        handle_login_failure
      end
    end

    def create_user_session(user)
      @user_session = current_account.user_sessions.new(user)
      @user_session.web_session = true
      if @user_session.save
        @current_user_session = @user_session
        @current_user ||= @user_session.record
        handle_login_success
      else
        handle_login_failure
      end
    end

    def handle_login_success
      perform_after_login
      redirect_to_mobile_success(@current_user) and return if auth_flag_set?(params[:fl], :mobile_login_flow)
      redirect_back_or_default('/') if grant_day_pass_for_portal
    end

    def handle_login_failure
      redirect_to_mobile_failure and return if auth_flag_set?(params[:fl], :mobile_login_flow)
      redirect_to login_url
    end

    def invalid?
      !logged_in? and (HOME_FEATURES & Support::PortalFeatures.list).none?
    end

    def create_user_session_for_mobile_pkce_login(user, response = nil)
      @user_session = current_account.user_sessions.new(user)
      @user_session.web_session = true
      if @user_session.save
        @current_user_session = @user_session
        @current_user = @user_session.record
        Rails.logger.info "FRESHID create_user_session (PKCE) :: a=#{current_account.try(:id)}, u=#{@current_user.try(:id)}"
        perform_after_login
        update_show_omnibar_flag(user) if current_account.freshid_phase3_enabled?
        set_freshid_session_info_in_session
        mobile_auth_success(@current_user)
      else
        cookies['mobile_access_token'] = { value: 'failed', http_only: true } if is_native_mobile?
        Rails.logger.error "FRESHID MOBILE LOGIN (PKCE) :: Failed :: a=#{current_account.try(:id)}"
        mobile_auth_failure('Session creation failed')
      end
    end

    def mobile_auth_success(user)
      resp_params = { login: 'success', token: user.mobile_auth_token, email: user.email, is_agent: user.agent?, requester_name: user.name,
                                                     account_id: Account.current.id, user_id: user.id }
      user_zone = TimeZone.find_time_zone
      resp_params['isOccasionalAgent'], resp_params['isDaypassConsumed'] = user.occasional_agent?, Time.use_zone(user_zone) { !!user.day_pass_granted_on }
      render json: resp_params, status: :ok
    end

    def mobile_auth_failure(message)
      render json: { login: 'failed', message: message }, status: 400
    end

    def perform_after_login
        remove_old_filters
        set_domain_cookie
        add_agent_to_round_robin
    end

    def check_current_user_session?
      current_account.er_server_side_session_mgmt? ? true : @current_user_session
    end

    def add_agent_to_round_robin
      return unless check_current_user_session? && current_user && current_user.agent? && current_user.agent.available? && current_account.features_included?(:round_robin)
      enqueue_toggle_agent_worker if !current_account.nullify_current_login? || (current_account.nullify_current_login? && first_consecutive_web_login?)
    end

    def remove_old_filters
      session_id = session[:session_id]
      remove_tickets_redis_key(HELPDESK_TICKET_FILTERS % { account_id: current_account.id, user_id: current_user.id, session_id: session_id })
    end

    def set_domain_cookie
      cookies[:helpdesk_url] = { :value => current_portal.host, :domain => AppConfig['base_domain'][Rails.env] } if current_portal
      # Http session aren't available on ember pages and hence setting the same to cookies
      cookies["fw-session-id"] = { value: params[:session_token], httponly: false, secure: false }
      # End
    end

    def authorize_via_freshworks_login_page?
      !session[:authorize]
    end

    def store_freshid_tokens(user, response)
      return if response.blank? || ( params.respond_to?(:key?) && params.key?(:fl) && auth_flag_set?(params[:fl], :mobile_login_flow))
      user.store_user_access_token(response[:access_token], response[:access_token_expires_in], false)
      user.store_user_refresh_token(response[:refresh_token], nil, false)
      user.freshid_authorization.save!
    end

    def remove_suppress_target_portal_flag
      key = Redis::RedisKeys.key(:er_signup_complete_suppress_target_portal, current_account.id)
      BaseRedis.remove_key(key) if BaseRedis.key_exists?(key)
    end

    def handle_mobile_authorization(user)
      if auth_flag_set?(params[:fl], :mobile_login_flow) && (user.nil? || !user.valid_user?)
        redirect_to freshid_v2_mobile_login_url and return true if auth_flag_set?(params[:fl], :authorize_flow)
        redirect_to_mobile_failure and return true
      end
      false
    end

    def first_consecutive_web_login?
      # allow only web login request to toggle agent availability and only for first login attempt i.e, when current_login_at is changed from nil to some time_stamp
      @user_session.record&.previous_changes&.include?(:current_login_at)
    end

    def store_web_request_info
      # store web_request in RequestStore before login request to fetch in after login first_consecutive_login check
      return unless current_account.nullify_current_login?
      RequestStore.store[:web_request] = web_request?
    end

    def enqueue_toggle_agent_worker
     SidekiqWorker.enqueue(Helpdesk::ToggleAgentFromAllGroups, { account_id: current_account.id,
        user_id: current_user.id, })
    end

    def check_sso_account_configuration
      return unless current_account.msp_enabled? || current_account.multi_account_msp_enabled?
      configuration_mismatch_count = current_account.get_config_mismatch_count_for_portals
      return if configuration_mismatch_count.eql?(0)
      render json: { configuration_mismatch: true, configuration_mismatch_count: configuration_mismatch_count }
    end

    def redirect_to_portal
      return if params[:hd].blank? || request.host.eql?(params[:hd])
      if Rails.env.development? || Rails.env.test?
        port = ":#{request.port}"
        protocol = 'http://'
      else
        port = ''
        portal = Portal.find_by(portal_url: params[:hd])
        protocol = ((portal.present? && !portal.ssl_enabled?) ? 'http://' : request.protocol)
        return if portal.blank?
      end
      redirect_to "#{protocol}#{params[:hd]}#{port}#{request.fullpath}"
    end

    def freshid_google_login?(response_token)
      auth_id = JWT.decode(response_token, nil, false).first['auth_entry_ids'].last['auth_id']
      Rails.logger.info "Freshworks support agent Google login :: #{auth_id == FRESH_ID_V2_CONFIG[:freshid_google_auth_id].to_s}"
      auth_id == FRESH_ID_V2_CONFIG[:freshid_google_auth_id].to_s
    end
end
