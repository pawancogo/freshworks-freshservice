class Auth::MsteamsAuthenticator < Auth::Authenticator

  def self.title
    "msteams".freeze
  end

  def after_authenticate(params)
    config_params = {
      'app_name' => "#{@app.name}",
      'tenant_id' => @omniauth["info"].tenant_id
    }
    set_redis_keys config_params
    @result.redirect_url = get_redirect_url
    @result.failed = true unless Integrations::MsteamsLegacyInstaller.new(@origin_account, @user_id, config_params).install
    @result
  end

  def register_middleware(omniauth)
    omniauth.provider(:msteams, Integrations::OAUTH_CONFIG_HASH["msteams"]["consumer_token"],
                      Integrations::OAUTH_CONFIG_HASH["msteams"]["consumer_secret"],
                      {callback_path: "/auth/msteams/callback"})
  end

  def get_redirect_url
    "#{@portal_url}/a/admin/msteams/settings?setup=true"
  end

  def set_redis_keys(config_params, expire_time = nil)
    key_options = { :account_id => @origin_account.id, :provider => @app.name}
    key_spec = Redis::KeySpec.new(Redis::RedisKeys::APPS_AUTH_REDIRECT_OAUTH, key_options)
    Redis::KeyValueStore.new(key_spec, config_params.to_json, {:group => :integration, :expire => expire_time || 300}).set_key
  end
end
