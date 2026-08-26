class Auth::Office365Authenticator < Auth::Authenticator

  def self.title
    "office365".freeze
  end

  def after_authenticate(params)
    access_token = @omniauth.credentials
    config_params = {
      'app_name' => "#{@app.name}",
      'oauth_token' => "#{access_token.token}",
      'refresh_token' => "#{access_token.refresh_token}"
    }
    set_redis_keys config_params, 3600
    @result.redirect_url = get_redirect_url
    @result
  end

  def register_middleware(omniauth)
    omniauth.provider(:office365, Integrations::OAUTH_CONFIG_HASH["office365"]["consumer_token"],
                      Integrations::OAUTH_CONFIG_HASH["office365"]["consumer_secret"])
  end

  def get_redirect_url
    redirect_url = ''
    redirect_url = '/a/admin/marketplace/gallery/rd' if @origin_account.freshid_org_v2_enabled?
    if @state == "agent".freeze
      return "#{@portal_url}/profiles/user_credential_install/office365"
    end
    "#{@portal_url}#{redirect_url}/integrations/office_calendar/new"
  end

  def set_redis_keys(config_params, expire_time = nil)
    key_options = { :account_id => @origin_account.id, :provider => @app.name, :user_id => @user_id}
    key_spec = Redis::KeySpec.new(Redis::RedisKeys::SSO_AUTH_REDIRECT_OAUTH, key_options)
    Redis::KeyValueStore.new(key_spec, config_params.to_json, {:group => :integration, :expire => expire_time || 300}).set_key
  end
end