class UserSessionsController < ApplicationController

include Redis::RedisKeys
include Redis::TicketsRedis
include SsoUtil
include GoogleLoginHelper
include Freshid::ControllerMethods

layout "user_sessions"
  prepend_around_action :rescue_from_shard_not_found , only: [:freshid_destroy]
  skip_before_action :check_privilege, :verify_authenticity_token
  skip_before_action :require_user, except: [:destroy, :freshid_destroy], raise: false
  skip_before_action :check_account_state
  skip_before_action :check_account_restriction
  skip_before_action :redirect_to_workspace_selection, only: [:signup_complete]  # redirection handled inside signup_complete.
  before_action :check_sso_params, only: :sso_login
  skip_before_action :check_day_pass_usage
  before_action :set_native_mobile, only: [:create, :destroy, :freshid_destroy]
  before_action :store_web_request_info, only: [:create, :saml_login, :sso_login, :destroy, :freshid_destroy]
  after_action :add_agent_to_round_robin, only: [:create, :saml_login, :sso_login], if: :allow_rr?
  before_action :redirect_to_freshid_login, only: [:create], if: :is_freshid_agent_and_not_mobile?
  
  def new
    flash.keep
    # Login normal supersets all login access (can be used by agents)
    if request.path == "/login/normal"
      # Redirect to support_home if normal login blocked
      redirect_to_freshid_login({ skip_sso_redirection: true }) and return if current_account.freshid_org_v2_enabled? && current_portal.default_sso_url.present?
      redirect_to support_home_path(params: {login_error: true}) and return if current_account.block_normal_login? || current_account.freshid_org_v2_enabled?
      create_user_session
    elsif current_portal.sso_enabled?
      sso_login_page_redirect
    else
      #Redirect to portal login by default
      return redirect_to support_login_path
    end
  end

  # Handles response from SAML provider
  def saml_login
    redirect_to(root_url, notice: t('admin.security.index.multiple_sso_login_warning')) and return unless current_portal.sso_enabled?
    saml_response = validate_saml_response(current_portal, params[:SAMLResponse])
    unless saml_response.valid?
      Rails.logger.error "Invalid SAML Response : #{saml_response.error_message.inspect}"
      flash[:error] = t(:'flash.login.failed') + " -  #{saml_response.error_message}"
      redirect_to login_normal_url and return
    end
    sso_data = saml_response_hash(saml_response)
    begin
      handle_sso_response(sso_data)
    rescue SsoFieldValidationError => error
      flash[:error] = t(:'flash.login.failed') + " - #{error.message} "
      # Till the time, we are fixing login/normal flash issue, we might need to log the error messages. 
      Rails.logger.error(flash[:error])
      redirect_to login_normal_url
    end
  end

  def sso_login
    if(params[:hash] == new_sso_hash)
      @current_user = current_account.user_emails.user_for_email(params[:email])  
      
      if @current_user && @current_user.deleted?
        Rails.logger.info t(:'flash.login.deleted_user', locale: :en)
        flash[:error] = t(:'flash.login.deleted_user')
        redirect_to login_normal_url and return
      end

      if current_account.multi_account_msp_enabled? && @current_user.try(:freshid_enabled_agent?)
        redirect_to_freshid_login and return
      end
      
      if !@current_user
        @current_user = create_user(params[:email],current_account,nil,params)
        @current_user.active = true
        @current_user.save
      elsif current_portal.sso_enabled?
        if(params[:first_name].present?)
          @current_user.first_name = params[:first_name]
          @current_user.last_name = params[:last_name] if params[:last_name].present?
        else
          @current_user.name =  params[:name]
        end
        @current_user.phone = params[:phone] unless params[:phone].blank?
        @current_user.active = true
        @current_user.save if @current_user.changed?
      end
      
      create_user_session(@current_user)
      @user_session.web_session = true unless is_native_mobile?
      if @user_session.save
        BaseRedis.set_key_and_expiry(Redis::RedisKeys.multi_key(:sso_hash_availability,current_account.id, params[:hash]), true ,SSO_ALLOWED_IN_SECS + SSO_CLOCK_DRIFT)
        if is_native_mobile?
          set_cookies_for_mobile @current_user
        end
        flash.discard
        @current_user_session = @user_session#assigned to get checked in add_agent_to_round_robin method in sso_util
        remove_old_filters  if @current_user.agent?
        if grant_day_pass_for_portal(true)
          redirect_url = params[:redirect_to]&.to_s
          redirect_back_or_default(redirect_url || '/')
        else
          Rails.logger.error "Failed to grant day passes."
          redirect_to login_normal_url
        end
      else
        Rails.logger.error "Failed to save user session. Errors : #{@user_session.errors.full_messages.inspect}"
        failed_login_redirect
      end
    else
      Rails.logger.error "The param hash value #{params[:hash].inspect} is incorrect."
      failed_login_redirect
    end  
  end

  def generate_random_hash(google_viewer_id, account)
     generated_hash = Digest::MD5.hexdigest(DateTime.now.to_s + google_viewer_id)
     key_options = { :account_id => account.id, :token => generated_hash}
     key_spec = Redis::KeySpec.new(AUTH_REDIRECT_GOOGLE_OPENID, key_options)
     Redis::KeyValueStore.new(key_spec, google_viewer_id, {:group => :integration, :expire => 300}).set_key
     return generated_hash
  end

  
  
  def show
    redirect_to :action => :new
  end
  
  def create  
    if is_native_mobile? && current_account.freshid_integration_enabled? && (user = find_freshid_user(params[:user_session][:email]))
      render_failed_login_template and return if user.present? && !user.valid_freshid_password?(params[:user_session][:password])
      create_user_session(user)
    else
      create_user_session(user_session_params.to_h)
    end
    @user_session.web_session = true unless is_native_mobile?
    if @user_session.save
      #Temporary hack due to current_user not returning proper value
      @current_user_session = @user_session
      @current_user = @user_session.record
      # Hack ends here
      if grant_day_pass_for_portal(is_native_mobile?)
        respond_to do |format|
          format.html {
            remove_old_filters if @current_user.agent? # Temporary
            redirect_back_or_default('/')
          }
          format.nmobile {
              render_json
          }
        end
      end
    # Unable to put 'grant_day_pass' in after_action due to double render
    else
      note_failed_login
      respond_to do |format|
        # format.mobile{
        #   flash[:error] = I18n.t("mobile.home.sign_in_error")
        #   redirect_to root_url
        # }
        format.html{
          redirect_to support_login_path
        }
        format.nmobile{# TODO-RAILS3
          err_resp = {login: "failed"}
          @user_session.errors.messages.each do |attribute, error|
            error.each do |err|
              err_resp.merge!(:attr => "#{attribute}", message: "#{err}")
              break # even if password & email passed here is incorrect, only email is validated first. so this array will always have one element. This break will ensure that if in case...
            end
          end
          render :json => err_resp
        } 
      end
      
    end
  end
  
  def destroy
    logout_user
    v2_logout = current_account.er_server_side_session_mgmt? || session[:_fid_state].present? || params[:view_portal_logout].present?
    Rails.logger.info "Logout from Freshid v2: #{v2_logout}"
    if v2_logout
      session.delete(:_fid_state)
      session.delete(:_fid_token)
      if current_account.er_server_side_session_mgmt?
        cookies.delete(:_fid_state)
        cookies.delete(:_fid_token)
      end
    end
    redirect_url = (params[:redirect_url].present? ? params[:redirect_url] : "#{support_home_url}?logged_out=true")
    return if current_portal.sso_enabled? and current_portal.sso_logout_url.present? and !is_native_mobile?
    redirect_to Freshid::V2::UrlGenerator.freshid_logout(redirect_url, current_portal.get_cname_logout_hd, current_portal.check_post_logout_redirect_flag) and return if v2_logout && current_account.freshid_org_v2_enabled? && !is_native_mobile?
    redirect_to freshid_logout(support_home_url) and return if current_user.present? && current_user.freshid_enabled_agent? && !is_native_mobile?
    respond_to do |format|
        format.html  {
          redirect_to root_url
        }
        format.nmobile{
          render :json => {:logout => 'success'}.to_json
        }
      end
  end

  def freshid_destroy
    logout_user
    return if current_portal.sso_enabled? and current_portal.sso_logout_url.present? and !is_native_mobile?
    # The redirect url is added here, for SSO FID Migration test configuration link
    # app/views/shared/_sso_acc_migration.html.erb
    if current_account.freshid_enabled? || params[:redirect_uri].present?
      redirect_to get_valid_redirect_url(params[:redirect_uri].to_s)
    else
      authenticate_with_freshid(false)
    end
  end

  def signup_complete
    @current_user = current_account.users.find_by(perishable_token: params[:token])
    if @current_user.nil?
      flash[:notice] = t('signup_complete_failed')
      return redirect_to login_url 
    end

    signup_via_aloha_complete = BaseRedis.key_exists?(
      Redis::RedisKeys::SIGNUP_VIA_ALOHA_COMPLETE % { account_id: current_account.id })

    new_freshid_signup = false
    if @current_user.active_freshid_user? && !signup_via_aloha_complete
      @current_user.deliver_admin_activation
      redirect_to support_login_url(params: {new_account_signup: true}) and return
    end
    if current_account.freshid_integration_enabled? && !@current_user.active_freshid_user?
      new_freshid_signup = @current_user.active = true
    end

    if current_account.er_server_side_session_mgmt?
      set_heimdall_cookie
      set_portal_authorization_cookie
    end
    create_user_session(@current_user)
    if @user_session.save
      if new_freshid_signup
        @current_user.primary_email.update({verified: false})
        @current_user.deliver_account_activation
      end
      if signup_via_aloha_complete
        BaseRedis.remove_key(Redis::RedisKeys::SIGNUP_VIA_ALOHA_COMPLETE % { account_id: current_account.id })

        # This redis Key added to skip the target portal URL in authorize callbacks For aloha signup
        # Once the above key is expired, internall the autharize callback will be invoked and this will set the switcher.
        BaseRedis.set_key_and_expiry(
          Redis::RedisKeys.key(:er_signup_complete_suppress_target_portal, current_account.id), true, 3.days.to_i)
      end
      redirect_to_getting_started
    else
      flash[:notice] = t('signup_complete_failed')
      render :action => :new
    end
  end

  protected

  # ITIL Related Methods starts here

  def redirect_to_getting_started
    unless current_account.google_domain
      redirect_to Admin::GettingStartedHelper::GET_STARTED_URL
    else
      redirect_to '/itil/integration/google' #itil_google_user_getting_started_index_path 
    end
  end

  def render_json
    if @current_user.password_expired?
      render :json => {login: 'failed', attr: 'base', message: t('mobile.home.password_expired_error')}
    else
      resp_params = { login: 'success', auth_token: @current_user.mobile_auth_token,
                                                     is_agent: !@current_user.customer?, requester_name: @current_user.name,
                                                     account_id: current_account.id, user_id: @current_user.id }
      user_zone = TimeZone.find_time_zone
      resp_params['isOccasionalAgent'], resp_params['isDaypassConsumed'] = @current_user.occasional_agent?, Time.use_zone(user_zone) { !!@current_user.day_pass_granted_on }
      render json: resp_params
    end
  end


  def saml_response_hash(saml_response)
    {
      :email => saml_response.email,
      :attributes => saml_response.attributes
    }
  end


  # ITIL Related Methods ends here

  private

    def user_session_params
      params.require(:user_session).permit(:email, :password, :remember_me)
    end

    def logout_user
      remove_old_filters if current_user && current_user.agent?
      # login_time ll be present only for a logged in user in case of 1st consecutive logout. So copy it to last_login_at just before nullifying it for web_request
      if !current_account.nullify_current_login?
        mark_agent_unavailable if  current_account.features_included?(:round_robin) && current_user && current_user.agent? && current_user.agent.available?
      else
        mark_agent_unavailable if update_login_time_for_rr
      end
      current_user&.remove_force_authn_redis_key(session.id) if  current_account.force_authn_for_public_url?
      cookies.delete(:assumed_user) if current_account.er_server_side_session_mgmt?
      current_user.assume_identity_audit(false) if session.key?(:original_user)
      session.delete :assumed_user if session.has_key?(:assumed_user)
      session.delete :original_user if session.has_key?(:original_user)
      if current_user_session
        current_user_session.nmobile = is_native_mobile?
        current_user_session.web_session = !is_native_mobile?
        current_user_session.destroy
      end
      if current_portal.sso_enabled? and current_portal.sso_logout_url.present? and !is_native_mobile?
        sso_redirect_url = generate_sso_url(current_portal.sso_logout_url)
        redirect_to sso_redirect_url and return
      end
    end

    def render_failed_login_template
      respond_to do |format|
        format.nmobile{
          render :json => { login: "failed", attr: :base, message: t('mobile.home.password_expired_error')}
        } 
      end
    end

    def remove_old_filters
      session_id = session[:session_id]
      remove_tickets_redis_key(HELPDESK_TICKET_FILTERS % { account_id: current_account.id, user_id: current_user.id, session_id: session_id })
    end

    def mark_agent_unavailable
      SidekiqWorker.enqueue(Helpdesk::ToggleAgentFromAllGroups, { :account_id => current_account.id,
        :user_id => current_user.id, :add_to_rr_redis => false })
    end

    def allow_rr?#in case of internal sso, this params is sent to avoid adding agent_id to round_robin_redis
      params[:skip_rr].blank?
    end

    def check_sso_params
      failed_login_redirect and return unless current_portal.sso_enabled?
      time_in_utc = get_time_in_utc
      if ![:name, :email, :hash].all? {|s| params.key? s} 
        flash[:notice] = t(:'flash.login.sso.expected_params')
        redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
      elsif !params[:timestamp].blank?
        if !params[:timestamp].to_i.between?((time_in_utc - SSO_ALLOWED_IN_SECS),( time_in_utc + SSO_CLOCK_DRIFT ))
           flash[:notice] = t(:'flash.login.sso.invalid_time_entry')
            redirect_to support_home_url
        elsif BaseRedis.key_exists?(Redis::RedisKeys.multi_key(:sso_hash_availability,current_account.id, params[:hash]))
          flash[:notice] = t(:'flash.login.sso.hash_usage_limit')
          redirect_to support_home_url
        end
      end
    end

    def failed_login_redirect
      cookies["mobile_access_token"] = { :value => 'failed', :http_only => true } if is_native_mobile?
      flash[:error] = t(:'flash.login.failed')
      redirect_to login_normal_url
    end

    def get_time_in_utc
      Time.now.getutc.to_i
    end
    
    def note_failed_login
      #flash[:error] = "Couldn't log you in as '#{params[:user_session][:email]}'"
      logger.warn "Failed login for '#{params.dig(:user_session, :email)}' from #{request.remote_ip} at #{Time.now.utc}"
    end
  
    def get_email(resp)
      if resp.status == :success
        session[:openid] = resp.display_identifier
        logger.debug "display_identifier is ::: #{resp.display_identifier}"
        ax_response = OpenID::AX::FetchResponse.from_success_response(resp)
        email = ax_response.data["http://axschema.org/contact/email"].first  
      else
        logger.debug "Error in get_email of UserSessionsController : #{resp.status}"   
      end
    end

    def set_cookies_for_mobile user
      cookies["mobile_access_token"] = { :value => user.mobile_auth_token , :http_only => true } 
      cookies["fd_mobile_email"] = { :value => user.email, :http_only => true } 
      cookies["is_agent"] = { :value => user.helpdesk_agent, :http_only => true }
      cookies["account_id"] = { value: current_account.id, http_only: true }
      cookies["user_id"] = { value: user.id, http_only: true }
    end

    def new_sso_hash
      key = "#{params[:name]}#{current_portal.shared_secret}#{params[:email]}#{params[:timestamp]}"
      params[:timestamp].blank? ? md5_digest_hash(key) : hmac_digest_hash(key)
    end

    def md5_digest_hash(key)
      Rails.logger.info('Inside method : md5_digest_hash')
      Digest::MD5.hexdigest(key)
    end

    def hmac_digest_hash(key)
      digest  = OpenSSL::Digest.new('MD5')
      OpenSSL::HMAC.hexdigest(digest,current_portal.shared_secret,key)
    end

    def create_user_session user={}
      @user_session = current_account.user_sessions.new(user)
    end

    def is_freshid_agent_and_not_mobile?
      !is_native_mobile? && params[:user_session].try(:[], :email) && freshid_agent?(params[:user_session][:email])
    end

    def rescue_from_shard_not_found
        begin
                yield
        rescue => e
                Rails.logger.info "Rescue from shard not found for freshid account: #{params[:redirect_uri].inspect}"
                redirect_url = params[:redirect_uri].to_s
                redirect_to redirect_url
        end
    end

    def update_login_time_for_rr
      login_time = current_user.current_login_at
      return false unless RequestStore[:web_request].present? && login_time.present?
      # unreached for second consecutive logout request and hence cannot update the user attributes
      current_user.current_login_at = nil
      current_user.last_login_at = login_time
      true
    end


    def get_valid_redirect_url(redirect_uri)
      return redirect_uri if is_native_mobile? && redirect_uri.eql?(mobile_logout_url)
      return redirect_uri if !is_native_mobile? && valid_host?(redirect_uri)
      support_login_path
    end

    def valid_host?(redirect_uri)
      begin
        normalized_url = redirect_uri.gsub(/[^\x00-\x7F]/) { |c| URI.encode_www_form_component(c) }
        host = URI.parse(normalized_url).host
        return false if host.blank?
        Account.current.portals.exists?(portal_url: host) || Account.current.full_domain.eql?(host)
      rescue => e
        Rails.logger.error "Error while validating host: #{redirect_uri}, m: #{e.message}"
        return false
      end
    end

    def mobile_logout_url
      Freshid::V2::UrlGenerator.mobile_logout_url(Account.current.full_domain, { logout: 'success' })
    end
end
