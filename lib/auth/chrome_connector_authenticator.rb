class Auth::ChromeConnectorAuthenticator < Auth::Authenticator

  def self.title
    "chrome-connector".freeze
  end

  def after_authenticate(params)
    access_token = @omniauth.credentials
    user_info = @omniauth.info
    config_hash = {
      'app_name' => "#{@app.name}",
      'oauth_token' => "#{access_token.token}",
      'refresh_token' => "#{access_token.refresh_token}",
      'iapp_id' => "#{@iapp_id}"
    }
    set_redis_keys config_hash, 3600
    unless user_info.blank? || user_info["email"].include?("gmail.com")
      if Integrations::GoogleAccount.account_exist?(@origin_account.id, Integrations::Constants::APP_NAMES[:"chrome-connector"], user_info["email"])
        Rails.logger.error "As already an account has been configured can not configure one more account."
        @result.redirect_url = get_redirect_url("already_exist")
        @result
      else
        @google_account = Integrations::GoogleAccount.new
        @google_account.account = @origin_account
        @google_account.token = config_hash['oauth_token']
        @google_account.secret = config_hash['refresh_token']
        @google_account.name = user_info["name"]
        @google_account.email = user_info["email"]
        @google_account.installed_application = @origin_account.installed_app_data(Integrations::Constants::APP_NAMES[:"chrome-connector"])
        @google_account.last_sync_status = { :status => :not_started }
        @google_account.save
        SidekiqWorker.enqueue(ChromeDeviceUpdater, { account_id: @origin_account.id, google_account_id: @google_account.id })
        @result.redirect_url = get_redirect_url
        @result
      end
    else
      @result.redirect_url = get_redirect_url("invalid")
      @result
    end
  end

  def register_middleware(omniauth)
    omniauth.provider(:google_oauth2, Integrations::OAUTH_CONFIG_HASH["chrome-connector"]["consumer_token"],
                      Integrations::OAUTH_CONFIG_HASH["chrome-connector"]["consumer_secret"])
  end

  def get_redirect_url(error='')
    redirect_url = ''
    redirect_url = '/a/admin/marketplace/gallery/rd' if  @origin_account.freshid_org_v2_enabled?
    return "#{@portal_url}#{redirect_url}/integrations/marketplace_apps/chrome-connector/edit" if error.blank?
    "#{@portal_url}#{redirect_url}/integrations/marketplace_apps/chrome-connector/edit?error=#{error}"
  end

end