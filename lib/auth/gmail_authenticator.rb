# frozen_string_literal: true
class Auth::GmailAuthenticator < Auth::Authenticator
  def self.title
    'gmail'
  end

  def initialize(options = {})
    super
    @return_to = options[:return_to]
  end

  def after_authenticate(params)
    access_token = @omniauth.credentials
    info = @omniauth.info
    config_params = {
      app_name: @app.name,
      oauth_token: access_token.token,
      instance_url: access_token.instance_url,
      refresh_token: access_token.refresh_token,
      email: @return_to.split('reply_email=')[1]
    }
    set_redis_keys config_params, 3600
    set_oauth_params(info)
    @result.redirect_url = @return_to
    @result
  end

  def register_middleware(omniauth)
    omniauth.provider(
      :gmail,
      Integrations::OAUTH_CONFIG_HASH['gmail']['consumer_token'],
      Integrations::OAUTH_CONFIG_HASH['gmail']['consumer_secret']
    )
  end

  def set_redis_keys(config_params, expire_time = nil)
    key_options = { account_id: @origin_account.id, provider: @app.name, email: config_params[:email] }
    key_spec = Redis::KeySpec.new(Redis::RedisKeys::MAILBOX_AUTH_REDIRECT_OAUTH, key_options)
    Redis::KeyValueStore.new(key_spec, config_params.to_json, {group: :integration, expire: expire_time}).set_key
  end

  def set_oauth_params(info)
    BaseRedis.save_full_hash_in_key(Redis::RedisKeys.key(:email_oauth_params, @user_id), {
      email: info.email,
      name: info.name,
      avatar: info.image,
      verified: true,
      provider: 'gmail'
    })
  end
end
