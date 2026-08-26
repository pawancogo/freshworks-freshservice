class Auth::QuickbooksAuthenticator < Auth::Authenticator

  def self.title
    "quickbooks"
  end

  def after_authenticate(params)
    config_params = {
      'app_name' => "#{@app.name}",
      'oauth_token' => "#{@omniauth.credentials.token}",
      'refresh_token' => "#{@omniauth.credentials.refresh_token}",
      'company_id' => params['realmId'],
      'token_renewal_date' => "#{@omniauth.credentials.expires_at}", #Time.now + Integrations::Quickbooks::Constant::TOKEN_RENEWAL_DAYS.days,
      'quickbooks_note' => "{{service_desk_name}} {{ticket.subject}}"
    }
    set_redis_keys config_params, 3600
    @result.redirect_url = get_redirect_url
    @result
  end

  def register_middleware(omniauth)
    omniauth.provider(:quickbooks_oauth2, Integrations::OAUTH_CONFIG_HASH["quickbooks"]["consumer_token"],
                      Integrations::OAUTH_CONFIG_HASH["quickbooks"]["consumer_secret"],
                      scope: 'com.intuit.quickbooks.accounting openid profile email phone address',
                      sandbox: Rails.env.development?)
  end

  def get_redirect_url
    redirect_url = ''
    redirect_url = '/a/admin/marketplace/gallery/rd' if @origin_account.freshid_org_v2_enabled?
    "#{@portal_url}#{redirect_url}/integrations/applications/oauth_install/#{@app.name}"
  end
end
