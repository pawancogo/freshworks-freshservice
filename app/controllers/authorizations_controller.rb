# encoding: utf-8
class AuthorizationsController < ApplicationController
  include Integrations::GoogleContactsUtil
  include Integrations::OauthHelper
  include HTTParty

  skip_before_action :check_privilege, :verify_authenticity_token, :check_session
  skip_before_action :set_current_account, :redactor_form_builder, :check_account_state, :set_time_zone,
                     :check_account_restriction, :check_day_pass_usage, :set_locale, only: [:create, :failure], raise: false
  before_action :require_user, only: [:destroy]

  def create
    Rails.logger.debug "@omniauth "+@omniauth.inspect
    failure and return if @omniauth.blank?
    @omniauth_origin = session["omniauth.origin"]
    if OAUTH2_PROVIDERS.include?(@omniauth['provider'])
      create_for_oauth2(@omniauth['provider'], params)
    elsif EMAIL_MARKETING_PROVIDERS.include?(@omniauth['provider'])
      create_for_email_marketing_oauth(@omniauth['provider'], params)
    end
  end

  def select_shard(&block)
    load_origin_info if ['create', 'failure'].include?(params[:action])
    raise ActionController::RoutingError, "Not Found" if @account_id.nil? and origin_required?
    Sharding.select_shard_of(@account_id || request.host) do
      yield
    end
  end

  def load_origin_info
    origin = request.env["omniauth.origin"].present? ? request.env["omniauth.origin"] : (params[:origin] || '')
    @omniauth = request.env['omniauth.auth'] 
    @provider = (@omniauth and @omniauth['provider']) ? @omniauth['provider'] : params[:provider]

    raise ActionController::RoutingError, "Not Found" if origin.blank? and origin_required?

    if /^\d+$/.match(origin)        # Fallback         
      origin = origin.to_i if origin_required?
      @app_name = Integrations::Constants::APP_NAMES[@provider.to_sym] unless @provider.blank?
      portal = Portal.find(origin.to_i)
      @account_id = portal.account_id if portal
    else
      origin = CGI.parse(origin)
      @app_name = origin['app_name'][0].to_s if origin.has_key?('app_name')
      @app_name ||= Integrations::Constants::APP_NAMES[@provider.to_sym] unless @provider.blank?
      @origin_user_id = origin.has_key?('user_id') ? origin['user_id'][0].to_i : params[:user_id]
      if origin.has_key?('id') 
        @account_id = origin['id'][0].to_i
        @portal_id = origin['portal_id'][0].to_i if origin.has_key?('portal_id') 
        @iapp_id = origin['iapp_id'][0].to_i if origin.has_key?('iapp_id')
      elsif origin.has_key?('pid') # Fallback
        origin = origin['pid'][0].to_i
        portal = Portal.find(origin.to_i)
        @account_id = portal.account_id if portal
      end
    end
  end

  def load_authorization
    @auth = Authorization.find_from_hash(@omniauth, current_account.id)
  end

  def origin_required?
    request.host == AppConfig['integrations_url'][Rails.env].gsub(/https?:\/\//i, '') or
     (Rails.env.development? and
      request.host == AppConfig['integrations_url'][Rails.env].gsub(/https?:\/\//i, '').gsub(/:3000/i,''))
  end

  def create_for_google(params)
    user_info = @omniauth['info']
    unless user_info.blank?
      if @omniauth_origin.blank? || @omniauth_origin.include?("integrations") 
        Rails.logger.error "The session variable to omniauth is not preserved or not set properly."
        @omniauth_origin = "install"
      end
      @google_account = Integrations::GoogleAccount.new
      @db_google_account = Integrations::GoogleAccount.find_by(account_id: current_account, email: user_info["email"])
      if !@db_google_account.blank? && @omniauth_origin == "install"
        Rails.logger.error "As already an account has been configured can not configure one more account."
        flash[:error] = t("integrations.google_contacts.already_exist")
        redirect_to edit_integrations_installed_application_path(params[:iapp_id]) 
      else
        @existing_google_accounts = Integrations::GoogleAccount.where(:account_id => current_account.id)
        @google_account.account = current_account
        @google_account.token = @omniauth['credentials']['token']
        @google_account.secret = @omniauth['credentials']['secret']
        @google_account.name = user_info["name"]
        @google_account.email = user_info["email"]
        @google_account.sync_group_name = "Freshdesk Contacts"
        Rails.logger.debug "@google_account details #{@google_account.inspect} existing_google_accounts #{@existing_google_accounts.inspect}"
        # Fetch all the groups
        @google_groups = @google_account.fetch_all_google_groups
        # Reuse the group id, if the group with same name already exist.
        @google_groups.each { |g_group|
          @google_account.sync_group_id = g_group.group_id if g_group.name == @google_account.sync_group_name
        }
        render 'integrations/google_accounts/edit'
      end
    end
  end

  def create_for_oauth2(provider, params)
    if OAUTH2_OMNIAUTH_CRENDENTIALS.include? provider
      access_token = @omniauth.credentials
    else
      access_token = get_oauth2_access_token(provider, @omniauth.credentials.refresh_token, @app_name)
    end
    config_params = { 
      'app_name' => "#{@app_name}",
      'refresh_token' => "#{@omniauth.credentials.refresh_token}",
      'oauth_token' => "#{access_token.token}"
    }
    case provider
      when "salesforce"
        config_params['instance_url'] = "#{access_token.params['instance_url']}"
      when "google_contacts"
        config_params['info'] = {"email" => @omniauth['info']['email'], "first_name" => @omniauth['info']['first_name'],
                                  "last_name" => @omniauth['info']['last_name'], "name" => @omniauth['info']['name']}
        config_params['origin'] = @omniauth_origin
        config_params['iapp_id'] = @iapp_id  
      when "box"
        config_params['email'] = @omniauth.extra.raw_info.login
      when "google_calendar"
        config_params['configs'] = { inputs: {} }
    end
    set_oauth_redirect_url(config_params)
  end

    def create_for_email_marketing_oauth(provider, params)
    config_params = {}
    config_params["mailchimp"] = "{'app_name':'#{provider}', 'api_endpoint':'#{@omniauth.extra.metadata.api_endpoint}', 'oauth_token':'#{@omniauth.credentials.token}'}" if provider == "mailchimp"
    config_params["constantcontact"] = "{'app_name':'#{provider}', 'oauth_token':'#{@omniauth.credentials.token}', 'uid':'#{@omniauth.uid}'}" if provider == "constantcontact"
    config_params = config_params[provider].gsub("'","\"")

    
    #Redis::KeyValueStore is used to store salesforce/nimble configurations since we redirect from login.freshdesk.com to the 
    #user's account and install the application from inside the user's account.
    key_options = { :account_id => @account_id, :provider => provider}
    key_spec = Redis::KeySpec.new(Redis::RedisKeys::APPS_AUTH_REDIRECT_OAUTH, key_options)
    Redis::KeyValueStore.new(key_spec, config_params, {:group => :integration, :expire => 300}).set_key
    app = get_integrated_app
    redirect_url = get_redirect_url(app,provider)
     
    redirect_to redirect_url
  end

  def create_session
    @user_session = @current_user.account.user_sessions.new(@current_user)
    if @user_session.save
      if grant_day_pass_for_portal
        if is_native_mobile?
          cookies["mobile_access_token"] = { value: @current_user.mobile_auth_token, http_only: true }
          cookies["account_id"] = { value: current_account.id, http_only: true }
          cookies["user_id"] = { value: @current_user.id, http_only: true }
        end
        redirect_back_or_default('/') 
      end
    else
      flash[:notice] = t(:'flash.g_app.authentication_failed')
      redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
    end
  end

  def show_deleted_message
    if params[:state]
      render body: t(:'flash.g_app.page_unavailable')
    else
      flash[:notice] = t(:'flash.g_app.page_unavailable')
      redirect_to login_url
    end
  end
  
  def make_usr_active
     @current_user.active = true 
     @current_user.save!
  end

  def create_for_sso(hash, user_account = nil)
    account = (user_account.blank?) ? current_account : user_account
    account.make_current
    if !@current_user.blank? and !@auth.blank?
      if @current_user.deleted?
        show_deleted_message
        return false
      end
      make_usr_active
    elsif !@current_user.blank?
      auth_user = @current_user.authorizations.new(:provider => hash['provider'], :uid => hash['uid'])
      auth_user.account_id = account.id
      auth_user.save
      make_usr_active
    else  
      @new_auth = create_from_hash(hash, account) 
      @current_user = @new_auth.user
    end
    create_session
    true
  end
  
  def create_from_hash(hash, account)
    user = account.users.new  
    user.name = hash['info']['name']
    user.email = hash['info']['email'] if hash['info']['email']
    user.helpdesk_agent = false
    user.active = true
    user.language = account.language
    user.save 
    user.reset_persistence_token! 
    auth = Authorization.new(:uid => hash['uid'], :provider => hash['provider'])
    auth.user_id = user.id
    auth.account_id = account.id
    auth.save
  end

  def failure
    port = (Rails.env.development? ? ":#{request.port}" : '')
    path = ''
    if @app_name.eql?(Integrations::Constants::APP_NAMES[:gmail]) || @app_name.eql?(Integrations::Constants::APP_NAMES[:outlook])
      path = session[:return_to]
    elsif @app_name
      app = Integrations::Application.find_by(name: @app_name)
      path = '/integrations/applications' if (app and !app.options[:user_specific_auth]) 
    end
    flash[:notice] = t(:'flash.g_app.authentication_failed')
    redirect_to portal_url+port+path
  end

  def portal_url account=nil
    account ||= Account.fetch_by_id(@account_id || DomainMapping.find_by(domain: request.host).account_id)
    portal = (@portal_id ? Portal.find(@portal_id) : account.main_portal_from_cache)
    protocol  = portal.ssl_enabled? ? 'https://' : 'http://'
    port = ''
    @portal_url = protocol + portal.host + port
  end

  def get_integrated_app
    @application ||= Integrations::Application.find_by(name: @app_name)
  end

  def destroy
    @authorization = current_user.authorizations.find(params[:id])
    @authorization.destroy
    redirect_to root_url
  end

  def get_redirect_url(app, name)
    path = portal_url
    redirect_url = origin_account.freshid_org_v2_enabled? ? ((name == 'box' && support_portal_user?) ? '' : '/a/admin/marketplace/gallery/rd') : ''
    if app.user_specific_auth?
      path += '/support' if support_portal_user?
      path += "#{redirect_url}/integrations/user_credentials/oauth_install/#{name}"
    else
      path += "#{redirect_url}/integrations/applications/oauth_install/#{name}"
    end
    path
  end

  def origin_account
    @origin_account ||= @account_id ? Account.fetch_by_id(@account_id) : current_account
  end

  def origin_user
    @origin_user ||= 
      origin_account.all_users.find_by(id: @origin_user_id) if origin_account && @origin_user_id
  end
 
  private
    def set_oauth_redirect_url(config_params)
      config_params = config_params.to_json
      app = get_integrated_app
      #Redis::KeyValueStore is used to store oauth2 configurations since we redirect from login.freshdesk.com to the
      #user's account and install the application from inside the user's account.
      key_options = { :account_id => @account_id, :provider => @app_name}
      key_spec = Redis::KeySpec.new(Redis::RedisKeys::APPS_AUTH_REDIRECT_OAUTH, key_options)
      Redis::KeyValueStore.new(key_spec, config_params, {:group => :integration, :expire => 300}).set_key
      redirect_url = get_redirect_url(app,@app_name)
      redirect_to redirect_url
    end

  def support_portal_user?
    origin_user && origin_user.customer?
  end

  OAUTH2_PROVIDERS = %w[google_calendar salesforce nimble google_oauth2 surveymonkey box slack google_contacts quickbooks freshbooks]
  CONFIG_PROVIDERS = ["google_oauth2","google_calendar"] # check if this is needed

  EMAIL_MARKETING_PROVIDERS = ["mailchimp", "constantcontact"]
  OAUTH2_OMNIAUTH_CRENDENTIALS = ["surveymonkey","slack"] 
end
