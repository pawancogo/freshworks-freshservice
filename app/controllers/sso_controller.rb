class SsoController < ApplicationController

  include Redis::RedisKeys
  include Redis::OthersRedis
  include SsoUtil
  include Freshid::ControllerMethods
  include Freshid::CallbackMethods

  skip_before_action :check_privilege
  before_action :get_redis_key, only: [:google_login]
  skip_before_action :check_privilege, :verify_authenticity_token, raise: false
  after_action :add_agent_to_round_robin, only: :oauth_yammer

  MOBILE_GOOGLE_SSO_VERIFY_URL = 'https://www.googleapis.com/oauth2/v3/tokeninfo'

  def login
    auth = current_account.authorizations.where(provider: params['provider'], uid: params['uid']).first
    unless auth.blank?
      curr_user = auth.user
      key_options = { :account_id => current_account.id, :user_id => curr_user.id, :provider => params['provider']}
      kv_store = Redis::KeyValueStore.new(Redis::KeySpec.new(Redis::RedisKeys::SSO_AUTH_REDIRECT_OAUTH, key_options))
      kv_store.group = :integration
      value = kv_store.get_key
      unless value.nil?
        Rails.logger.info('Inside method : login')
        random_hash = Digest::MD5.hexdigest(value)
        expiry = value.to_i + TIMEOUT
        curr_time = (DateTime.now.to_f * 1000).to_i
        if(random_hash == params['s'] and curr_time <= expiry)
          user_session = curr_user.account.user_sessions.new(curr_user)
          kv_store.remove_key
          if user_session.save
            if is_native_mobile?
             set_cookies_for_mobile curr_user
            end
            redirect_back_or_default(root_path)
          end
          return
        end
      end
      flash[:notice] = t(:'flash.g_app.authentication_failed')
      redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
    end
  end

  def mobile_sso_login
    if params[:provider] == 'google'
      email_id = mobile_sso_google(params[:id_token], params[:platform])
      if email_id.blank?
        render status: 200, json: { login: 'failed', auth_token: "", error_code: 2111 } #2111 - Invalid mobile token
      else
        @current_user = current_account.users.find_by(email: email_id)
        if @current_user.present?
          if grant_day_pass_for_portal
            render status: 200, json: { login: 'success', auth_token: "#{@current_user.mobile_auth_token}", is_agent: @current_user.helpdesk_agent ,
                                        account_id: current_account.id, user_id: @current_user.id }
          else
            render  status: 403, json: {errors: {error: I18n.t('agent.day_pass_expired')}} #403 - Insufficient day pass  
          end
        else
          render status: 200, json: { login: 'failed', auth_token: "", error_code: 2113 } #2113 - This email address is not registered in Freshservice
        end
      end
    else
      render status: 200, json: { login: 'failed', auth_token: "", error_code: 2114 } #2114 - Invalid mobile provider
    end
  end

  def google_login
    protocol = current_account.ssl_enabled? ? "https" : "http"
    if @current_user.nil? || @current_user.deleted
      user_deleted
    else
      if freshid_agent?(@current_user.email, current_account)
        if !current_user_session
          session[:google_domain_email] = @current_user.email
          redirect_to freshid_authorize(existing_freshid_session_sso_index_url, freshid_logout_url) and return
        elsif (current_user_session.user == @current_user) && grant_day_pass_for_portal
          redirect_back_or_default(root_url)
          return
        else
          return redirect_to_freshid_login 
        end
      end
      make_user_active
      create_user_session(protocol)
    end
  end

  def existing_freshid_session
    user = fetch_user_by_code(params[:code], existing_freshid_session_sso_index_url, current_account)
    google_domain_email = session.delete(:google_domain_email)
    if user.try(:email) == google_domain_email
      @current_user = user
      create_user_session(current_account.ssl_enabled? ? "https" : "http")
    else
      return redirect_to_freshid_login 
    end
  end

  def oauth_yammer
    redis_oauth_key = Itil::RedisKeys::YAMMER_OAUTH_SSO % {:domain => params['domain']}
    redis_oauth_value = get_others_redis_key(redis_oauth_key)
    ret_user = current_account.user_emails.user_for_email(redis_oauth_value)
    @current_user = ret_user
    remove_others_redis_key(redis_oauth_key)
    protocol = current_account.ssl_enabled? ? "https" : "http"
    if ret_user.nil? || ret_user.deleted
      show_deleted
    else
      @user_session = current_account.user_sessions.new(@current_user)
      @user_session.save!
      @current_user_session = @user_session # assigned to get checked in add_agent_to_round_robin method in sso_util
      return unless grant_day_pass_for_portal

      redirect_url = protocol + '://' + current_account.host
      redirect_back_or_default redirect_url
    end
  end

  private

    def mobile_sso_google(id_token, platform)      
      gsso_response = HTTParty.post(MOBILE_GOOGLE_SSO_VERIFY_URL, body: { id_token: id_token }).parsed_response
      return nil if gsso_response.has_key?('error_description')
      client_id_name = (platform.downcase == 'ios' ? 'client_id_ios' : 'consumer_token')   
             
      if gsso_response['aud'] == Integrations::OauthHelper::get_oauth_keys['google_login'][client_id_name] &&
        ['accounts.google.com', 'https://accounts.google.com'].include?(gsso_response['iss'])
        gsso_response['email']
      else
        nil
      end
    end

    def get_redis_key
      redis_oauth_key = GOOGLE_OAUTH_SSO % {:domain => params['domain'],:uid => params['uid']}
      redis_oauth_value = get_others_redis_key(redis_oauth_key)
      @current_user = current_account.user_emails.user_for_email(redis_oauth_value)
      remove_others_redis_key(redis_oauth_key)
    end

    def user_deleted
      flash[:notice] = t('google_signup.signup_google_error.error_message')
      redirect_to login_url
    end

    def create_user_session(protocol)
      @user_session = current_account.user_sessions.new(@current_user)
      if @user_session.save
        return unless grant_day_pass_for_portal
        if is_native_mobile?
          set_cookies_for_mobile @current_user
        end
        session[:return_to] = protocol+"://"+portal_url + session[:return_to].to_s
        redirect_back_or_default('/')
      else
        redirect_to login_url
      end
    end

    def portal_url
      params['portal_url'].present? ? params['portal_url'] : current_account.host
    end

    def make_user_active
      @current_user.active = true
      @current_user.save if @current_user.changed?
    end

    def set_cookies_for_mobile user
      cookies["mobile_access_token"] = { :value => user.mobile_auth_token, :http_only => true }
      cookies["fd_mobile_email"] = { :value => user.email, :http_only => true }
      cookies["is_agent"] = { :value => user.helpdesk_agent, :http_only => true }
      cookies["account_id"] = { value: current_account.id, http_only: true }
      cookies["user_id"] = { value: user.id, http_only: true }
    end

    def show_deleted
      flash[:notice] = t('g_app.deleted')
      redirect_to login_url
    end
  TIMEOUT = 60000
end
