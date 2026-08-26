class GoogleLoginController < AccountsController
	include GoogleLoginHelper
	include GoogleOauth
  include Itil::RedisKeys

  CUSTOM_LAYOUT_ACTIONS = ["create_account_from_google", "create_account_google", "marketplace_login"].deep_freeze

  around_action :select_shard, except: :create_account_google
  skip_before_action :check_privilege
  before_action :login_account, only: [:create_account_from_google]
  before_action :ensure_proper_protocol
  
  def marketplace_login
    redirect_to construct_google_auth_url(false, 'google_login')
  end

  def google_gadget_login #endpoint given for app install in google_gadget
    redirect_to construct_google_auth_url(false, 'google_gadget_oauth2')
  end

  def portal_login
    if current_account.features_included?(:google_signin)
      redirect_to construct_google_auth_url(true, 'google_login')
    else
      if is_native_mobile?
        render :file =>'public/mobile_error.html', :status => 403, :layout => false 
      else  
        flash[:notice] = I18n.t(:'flash.general.access_denied')
          redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
        end
    end
  end

  def create_account_from_google #return url endpoint for all google_apps
    state_params['full_domain'].present? ? login_from_portal : (state_params['mode'][0] == "1" ? login_from_marketplace : perform_user_import)
    if @login_account.present?
      @login_account.make_current
      activate_user_and_redirect
    end
  end

  def create_account_google
    @signup = Signup.new(params[:signup].to_hash)
    if @signup.save
      add_to_crm       
      redirect_to signup_complete_url(:token => @signup.account.agents.first.user.perishable_token, :host => @signup.account.full_domain)
    #redirect to google.... else to the signup page
    else
      @account = @signup.account
      @user = @signup.user
      @call_back_url = params[:call_back]
      render 'google_signup/signup_google'
    end    
  end

  private
    def select_shard(&block)
      account_domain_or_id = request.host
      if integrations_url?
        account_domain_or_id = actual_domain ||
          find_account_by_google_domain(request_domain)
        @request_host = account_domain_or_id unless account_domain_or_id.blank?
      end
      Sharding.select_shard_of(account_domain_or_id || request.host) do
        @request_host = account_domain_or_id.nil? ? request.host : account_domain_or_id.is_a?(Integer) ? Account.fetch_by_id(account_domain_or_id).full_domain : account_domain_or_id
        yield
      end
    end

    def integrations_url?
      request.host == AppConfig['integrations_url'][Rails.env].gsub(/https?:\/\//i, '') or
       (Rails.env.development? and
        request.host == AppConfig['integrations_url'][Rails.env].gsub(/https?:\/\//i, '').gsub(/:3000/i,''))
    end

    def auth_hash
      @auth_hash ||= request.env['omniauth.auth'] || {}
    end

    def login_from_portal
      redirect_to "http://#{requested_portal_url}" and return if @login_account.blank?
    end

    def requested_portal_url
      if state_params.present? && (state_params['portal_url'] || state_params['full_domain']).present?
        @portal_url ||= state_params['portal_url'].present? ? Portal.find_by(portal_url: state_params['portal_url'][0].to_s).portal_url : login_account && login_account.host
      elsif login_account
        login_account.host
      else
        request.host
      end
    end

    def google_viewer_id_from_state
      if params[:state].present?
        google_viewer_id = state_params['gv_id'] ? state_params['gv_id'][0].to_s : nil
      else
        nil
      end
    end

    def login_from_marketplace
      perform_user_import
      create_account_user and return if @login_account.nil?
    end

    def state_params
      if params[:state].present?
        @state_params ||= CGI.parse(params[:state])
      end
    end

    def actual_domain
      (state_params && state_params['full_domain'].present?) ? state_params['full_domain'][0].to_s : nil
    end

    def login_account
      return @login_account if @login_account && @login_account.present?
      if state_params['full_domain'].present?
        @login_account = Account.find_by(full_domain: state_params['full_domain'][0].to_s)
      elsif request_domain.present?
        account_id = find_account_by_google_domain(request_domain)
        @login_account = Account.fetch_by_id(account_id)
      end
    end

    def activate_user_and_redirect
      request_domain = requested_portal_url
      google_viewer_id = google_viewer_id_from_state
      if google_viewer_id.present? # Request is from Gadget.
        google_gadget_auth(google_viewer_id)
        render body: @notice and return unless @gadget_error.nil?
        render body: t("integrations.gmail_gadgets.success") and return
      else # Request is not from Gadget.
        verify_domain_user # verify_domain_user creates a user and makes him active if the user is not present.
      end
      mode = state_params['mode'][0]== "2" ? "import" : "oauth"
      set_redis_and_redirect(request_domain, email, @login_account, uid,mode)
    end

    def set_redis_key_for_import(request_domain,token)
      redis_oauth_key = GOOGLE_OAUTH_TOKEN % {:domain_name => request_domain}
      set_others_redis_key(redis_oauth_key,token)
      #redirect_url = construct_redirect_url(domain_account, request_domain, "import","")
    end

    def perform_user_import
      token = auth_hash.credentials.token
      set_redis_key_for_import(@request_domain,token)
    end

    def choose_layout
      CUSTOM_LAYOUT_ACTIONS.include?(action_name) ? SIGNUP_GOOGLE_LAYOUT : APPLICATION_LAYOUT
    end

end