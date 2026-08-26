# frozen_string_literal: true
class Auth::BoxAuthenticator < Auth::Authenticator
  def self.title
    'box'.freeze
  end

  def register_middleware(omniauth)
    omniauth.provider(:box, Integrations::OAUTH_CONFIG_HASH['box']['consumer_token'],
                      Integrations::OAUTH_CONFIG_HASH['box']['consumer_secret'],
                      { callback_path: '/auth/box/callback' })
  end
end
