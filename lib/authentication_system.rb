module AuthenticationSystem
  
  def self.included(base)
    base.helper_method :current_user_session, :current_user, :logged_in?, :revert_current_user, :is_assumed_user?, :is_allowed_to_assume?, :allowed_to_assume_identity?, :clear_assumed_session, :original_user_obj
  end

  def login_required
      if !current_user
        return false
      end
  end


  private

    def is_assumed_user?
      account = @current_account || Account.current
      return false if account.blank?

      begin
        if account.er_server_side_session_mgmt?
          return false if cookies.blank?
          cookies.signed[:assumed_user].present?
        else
          return false if session.blank?
          session.key?(:assumed_user)
        end
      rescue StandardError => e
        # Return false when called outside HTTP context (e.g., from workers)
        Rails.logger.error("is_assumed_user? called outside HTTP context: #{e.message}")
        false
      end
    end
  
    def is_allowed_to_assume?(user)
      return false if 
        is_assumed_user? or !current_user.can_assume?(user) 
      if user.customer?
        privilege?(:assume_contact_identity)
      else
        current_user.user_workspaces(:assume_agent_identity).present?
      end
    end

    def allowed_to_assume_identity?(original_user, assumable_user)
      have_access = assumable_user.customer? ? original_user.privilege?(:assume_contact_identity, options: { check_for_any_workspace: true }) : original_user.privilege?(:assume_agent_identity, options: { check_for_any_workspace: true })
      have_access && original_user.can_assume?(assumable_user)
    end

    def original_user_obj
      current_account.er_server_side_session_mgmt? ? original_user_from_heimdall_header : current_account.users.find_by(id: session[:original_user])
    end

    def heimdall_auth_obj
      FsApi::Auth::FreshidHeimdallAuthentication.new(request.headers, cookies)
    end

    def original_user_from_heimdall_header
      Rails.logger.debug("Fetching original user from heimdall header #{@org_user_from_heimdall_header.inspect}")
      @org_user_from_heimdall_header ||= current_account.users.find_by(id: cookies.signed[:original_user])
    end

    def clear_assumed_session
      revert_current_user
      clear_assume_identity_cookies if current_account.er_server_side_session_mgmt?
      Current.original_user = nil
      Thread.current[:original_user_rec] = nil
      session.delete :original_user
      session.delete :assumed_user
    end

    def clear_assume_identity_cookies
      cookies.delete :assumed_user
      cookies.delete :original_user
    end

    def assume_identity_for_user(user)
      if is_allowed_to_assume?(user)
        session[:original_user] = current_user.id
        session[:assumed_user] = user.id
        Current.original_user = current_account.er_server_side_session_mgmt? ? current_user.id : session[:original_user]
        if current_account.secret_groups_enabled?
          Thread.current[:original_user_rec] = current_account.er_server_side_session_mgmt? ? current_user : current_user_session.record
        end
        if current_account.er_server_side_session_mgmt?
          cookies.signed[:original_user] = current_user.id
          cookies.signed[:assumed_user] = user.id
        end
        true
      else
        false
      end
    end

    def allowed_to_assume_with_api?(user)
      return false if !user.api_assumable?
      user.customer? ? privilege?(:assume_contact_identity) : privilege?(:assume_agent_identity)
    end

    def current_user_session
      return @current_user_session if defined?(@current_user_session)
      return if from_discovery?
      Rails.logger.info("current_user_session heimdall header #{api_request?} : #{current_account.freshid_integration_enabled?} ::  #{(freshid_authorized? == false)}")
      return if api_request? && current_account.freshid_integration_enabled? && (freshid_authorized? == false)
      if is_native_mobile? || (is_hybrid? && current_account.hybrid_view?)
        handle_mobile_authentication(request,params)
      else
        assume_agent_email = handle_api_key(request, params)
      end
      @current_user_session = Sharding.run_on_primary { current_account.user_sessions.find }
      handle_assume_identity_for_api(assume_agent_email) unless assume_agent_email.blank?
      @current_user_session
    end

    def from_discovery?
      %w(FreshServiceAgent FreshServiceProbe).include?(request.headers['HTTP_USER_AGENT'])
    end

    def handle_mobile_authentication(request,params)
      user_credentials = decode_auth_credentials
      if user_credentials.present?
        token = user_credentials[0] 
        payload = token.split(".")[1]         
        if payload.nil?
          params['k'] = token
          return 
        end
        user = fetch_mobile_user(Base64.decode64(payload))
        if request.headers['Mobile-Login-V2'] == "true"
            secret = user.mobile_jwt_secret_v2 if user.present? && user.mobile_persistent_token.present? && !user.password_expired?
        else
            secret = user.mobile_jwt_secret if user.present? && !user.password_expired?
        end
        begin
          decoded_token = decode_mobile_auth_token(token, secret.to_s) 
        rescue JWT::DecodeError
          Rails.logger.error "Invalid Mobile JWT Token"
        else 
          #Creating session since user is available at this point. No need for user_session.find
          #params['k'] = user.single_access_token          
          Sharding.run_on_primary { current_account.user_sessions.create(user) }
        end
      end
    end

    def fetch_mobile_user(payload)
      payload = JSON.parse(payload, symbolize_names: true)
      if valid_payload?(payload)
        case payload[:type]
        when "email"
          current_account.user_emails.user_for_email(payload[:id])
        else
          Rails.logger.error "Mobile Auth :: Unsupported Login Type :: #{payload[:type]}"
        end
      end
    end

    def valid_payload?(payload)
      payload.key?(:type) && payload.key?(:id)
    end
    
    def handle_api_key(request, params)
      if params['k'].blank?
        if api_request?
          # Handling the api key authentication.
          api_key_split = decode_auth_credentials
          if api_key_split.present?
            #Restrict accessing private apis using api key
            head :forbidden and return if private_api? && !(EnvHelper.ci? || EnvHelper.test? || EnvHelper.staging?)

            params['k'] = api_key_split[0]
            # Assume identity
            if api_key_split.size > 1
              matched = /assume=(.*)/.match(api_key_split[1])
              if !matched.blank? and matched.size > 1
                return matched[1]
              end
            end
          end
        end
      elsif params['format'] != "widget"
        params['k'] = nil
        Rails.logger.error "Single access token based auth requested for non widget based page.  Removing single access token."
      end
    end

    def api_request?
      SUPPORTED_API_KEY_FORMATS.include?(params['format'])
    end

    def freshid_authorized?
      api_key_split = decode_auth_credentials
      return if api_key_split.nil?
      return true if !api_key_split[0].include?('@') # Return if API Key auth
      user = current_account.users.find_by(email: api_key_split[0])
      return false if user.nil? || !user.valid_user?
      valid = user.valid_freshid_password?(api_key_split[1])
      valid ? Sharding.run_on_primary { current_account.user_sessions.create(user) } : (@current_user_session = nil)
      return valid
    end

    def decode_auth_credentials
       http_auth_header = request.headers['HTTP_AUTHORIZATION']
       basic_auth_match = http_auth_header.present? ? /Basic (.*)/.match(http_auth_header) : nil
       return nil if basic_auth_match.blank? || basic_auth_match.length <= 1
       api_key_with_x = Base64.decode64(basic_auth_match[1])
       return api_key_with_x.split(":")
    end

    def handle_assume_identity_for_api(assume_agent_email)
      if api_request?
        error_code = "unauthorized"
        unless @current_user_session.blank?
          assume_agent = current_account.user_emails.user_for_email(assume_agent_email)
          puts "assume_agent : #{assume_agent.inspect}"
          if assume_agent.blank?
            error_code = "assuming_identity_user_does_not_exist"
          elsif allowed_to_assume_with_api?(assume_agent)
            session[:assumed_user] = assume_agent.id
            return true
          else
            error_code = "assuming_identity_not_allowed"
          end
        end
        @current_user_session = nil
        error_msg = {:status=>:error, :error_code=>error_code, :message=>I18n.t("#{error_code}_msg")}
        respond_to do |format|
          format.xml { render :xml => error_msg.to_xml(:root=>"result"), :status => :unauthorized }
          format.json { render :json => error_msg.to_json, :status => :unauthorized }
        end
        return false
      end
    end

    def log_out!
      current_user_session.destroy if current_user_session 
      @current_user = nil
      @current_user_session = nil
    end
  
    def current_user
      return @current_user if defined?(@current_user)
      # For mobile login v3, we will have freshid token in header and for others we can check for server side session management flag. This is to ensure that existing mobile apps are not broken until they migrate to login v3.
      (Account.current&.er_server_side_session_mgmt? && server_side_authentication_enabled_for_mobile?) ? set_user_from_heimdall_headers : load_user_from_session
    end

    def revert_current_user
      if Account.current.er_server_side_session_mgmt?
        @current_user = original_user_from_heimdall_header
      else
        @current_user = current_account.users.find session[:original_user] if session.key?(:original_user)
      end
    end

    def load_user_from_session
      Rails.logger.info("Load user via legacy session")
      if current_user_session
        assumed_user = current_account.users.find session[:assumed_user] if session.key?(:assumed_user)
        if session.key?(:original_user)
          Current.original_user = session[:original_user]
          @original_user = current_user_session.record if current_account.secret_groups_enabled?
        end
        @current_user = session.key?(:assumed_user) ? assumed_user : current_user_session.record
      end
    end

  def set_user_from_heimdall_headers
    Rails.logger.info("Load user via FW-heimdall headers")
    Current.original_user = cookies.signed[:original_user] if cookies.signed[:original_user].present?
    # Try Heimdall first, fallback to legacy session logic
    @current_user = heimdall_auth_obj.authenticate || fallback_to_legacy_session
  end

  def fallback_to_legacy_session
    Rails.logger.info "Falling back to legacy session #{Account.current.admin_email}"
    curr_user = load_user_from_session
    original_user = session.key?(:assumed_user) ? @original_user : curr_user
    # Allow fallback only current user is a signup user admin with unverified email
    return nil unless original_user && !original_user&.primary_email&.verified? && original_user.email == Account.current.admin_email
    Rails.logger.info "Falling back to legacy session curr_user #{curr_user}"
    curr_user
  end
  
    def require_user

      unless authorized?
        respond_to do |wants|
          wants.html do
            store_location
            flash[:notice] = password_expired? ? I18n.t(:'flash.general.password_expired') : I18n.t(:'flash.general.need_login')
            redirect_to login_url
          end
          
          wants.json do
            render :json => { :error => 'Login required' }, :status => :unauthorized
          end
        end
        return false
      end
    end

    def require_no_user
      if current_user
        store_location
        flash[:notice] = I18n.t(:'flash.general.login_not_needed')
        redirect_to root_url
        return false
      end
    end
  
    def store_location
      return if Account.current.emb_prevent_redirect_for_sub_resources? && !navigational_request?
      session[:return_to] = request.fullpath
    end

    # Returns true only for top-level document navigation requests.
    def navigational_request?
      fetch_mode = request.headers['Sec-Fetch-Mode']
      fetch_dest = request.headers['Sec-Fetch-Dest']

      if fetch_mode.present? || fetch_dest.present?
        # Modern browsers: trust the Fetch Metadata headers
        fetch_mode == 'navigate' && fetch_dest == 'document'
      else
        # Fallback for older browsers: document navigations include text/html in Accept
        request.accepts.any? { |mime| mime.to_s.include?('text/html') }
      end
    end
  
    def redirect_back_or_default(default)
      redirect_to(session[:return_to] || default)
      session[:return_to] = nil
    end

    def freshid_auth_failure_redirect_back(flash_message_key = nil, default = '/', error_flash = false)
      redirect_path = session.delete(:freshid_auth_failure_return_to)
      if error_flash && flash_message_key.present?
        flash[:error] = I18n.t(flash_message_key)
      elsif flash_message_key.present?
        session[:flash_message] = I18n.t(flash_message_key)
      end
      redirect_to(redirect_path || default)
    end

    def authenticate_admin
      authenticate_or_request_with_http_basic do |user, password|
        password_hash = Digest::MD5.hexdigest(password)
        user == 'super' && password_hash == "e621cfc8e4ee61466898a0b65279b111"
      end
    end

    def logged_in?
      current_user
    end

    def authorized?
      current_user
    end

    def grant_day_pass_for_portal(no_redirect = false, from_support_portal = false)
      flag = true
      if qualify_for_day_pass? && day_pass_not_granted_today?
        flag = if day_passes_available?
          handle_day_pass_availability
        else
          handle_day_pass_granting(no_redirect, from_support_portal)
        end
      end
      flag
    end

    def day_pass_not_granted_today?
      Time.use_zone(TimeZone.find_time_zone) { !current_user.day_pass_granted_on }
    end

    def handle_day_pass_availability
      session[:day_pass_redirect_url] = request.fullpath
      public_or_mobile_api?
    end

    def handle_day_pass_granting(no_redirect, from_support_portal)
      if from_support_portal && !current_account.day_pass_config.grant_day_pass(current_user, params)
        session[:day_pass_not_available] = true
        return false
      end
      redirect_to support_home_url and return unless no_redirect

      true
    end

    def day_passes_available?
      !public_or_mobile_api? && current_account.day_pass_config.are_passes_available?
    end

    def public_or_mobile_api?
      public_api? || is_native_mobile?
    end

    # Check qualify_for_day_pass? method in api_applciation_controller if this method is modified.
    def qualify_for_day_pass?
      current_user && current_user.occasional_agent? && !current_account.subscription.trial? && !is_assumed_user?
    end

    def public_api?
      @public_api ||= ['/api/v2/', '/support', '/freshid'].any? { |path| request.fullpath.starts_with?(path) }
    end

    def day_pass_expired_json
      render json: {errors: {error: I18n.t('agent.day_pass_expired')}}, status: 403
    end

    SUPPORTED_API_KEY_FORMATS = ['xml', 'json', 'widget']

    def check_for_available_passes
      return false unless qualify_for_day_pass?

      return current_user.check_pass_granted_or_available
    end

    def check_day_pass_usage
      return
    end
end
