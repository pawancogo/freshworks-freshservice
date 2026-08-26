class Auth::SalesforceAuthenticator < Auth::Authenticator

  def self.title
    "salesforce".freeze
  end

  def after_authenticate(params)
    access_token = @omniauth.credentials
    config_params = {
      'app_name' => "#{@app.name}",
      'oauth_token' => "#{access_token.token}",
      'instance_url' => "#{access_token.instance_url}",
      'refresh_token' => "#{access_token.refresh_token}"
    }
    installed_app = Account.fetch_by_id(@origin_account.id).installed_app_data(Integrations::Constants::APP_NAMES[:salesforce])
    config_params.merge!({ 'reoauth_status' => 'v1' }) if installed_app.present?
    set_redis_keys config_params, 3600
    @result.redirect_url = get_redirect_url(installed_app.present?)
    @result
  end

  def register_middleware(omniauth)
    omniauth.provider :salesforce,
                      :setup => lambda { |env|
      strategy = env["omniauth.strategy"]
      strategy.options[:client_id] = Integrations::OAUTH_CONFIG_HASH["salesforce"]["consumer_token"]
      strategy.options[:client_secret] = Integrations::OAUTH_CONFIG_HASH["salesforce"]["consumer_secret"]
    }
  end

  def get_redirect_url(app_installed = false)
    redirect_url = ''
    redirect_url = '/a/admin/marketplace/gallery/rd' if  @origin_account.freshid_org_v2_enabled?
    app_installed ? "#{@portal_url}#{redirect_url}/integrations/salesforce/edit" : "#{@portal_url}#{redirect_url}/integrations/salesforce/new"
  end
end
