# frozen_string_literal: true
class Auth::OutlookAuthenticator < Auth::Authenticator
  def self.title
    'outlook'
  end

  def initialize(options = {})
    super
    @return_to = options[:return_to]
  end

  def after_authenticate(params)
    access_token = @omniauth.credentials
    # We set email to the reply_email that we are sending via params. This is used to store the refresh token again the reply_email.
    # Avoids refresh token retreival issue with username and reply_email differences for all mailboxes.
    config_params = {
      app_name: @app.name,
      oauth_token: access_token.token,
      refresh_token: access_token.refresh_token,
      email: @return_to[/reply_email=([^&]+)/, 1]
    }
    set_redis_keys config_params, 3600
    set_oauth_params(@omniauth.info)
    @result.redirect_url = @return_to
    @result
  end

  def register_middleware(omniauth)
    omniauth.provider(
      :outlook,
      Integrations::OAUTH_CONFIG_HASH['outlook']['consumer_token'],
      Integrations::OAUTH_CONFIG_HASH['outlook']['consumer_secret']
    )
  end

  def set_redis_keys(config_params, expire_time = nil)
    key_options = { account_id: @origin_account.id, provider: @app.name, email: config_params[:email]}
    key_spec = Redis::KeySpec.new(Redis::RedisKeys::MAILBOX_AUTH_REDIRECT_OAUTH, key_options)
    Redis::KeyValueStore.new(key_spec, config_params.to_json, {group: :integration, expire: expire_time}).set_key
  end

  def set_oauth_params(info)
    BaseRedis.save_full_hash_in_key(Redis::RedisKeys.key(:email_oauth_params, @user_id), {
      email: info.email,
      name: info.name,
      avatar: '', # @omniauth.extra.photo
      verified: true,
      provider: 'outlook'
    })
  end
end
