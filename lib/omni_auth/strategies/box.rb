# frozen_string_literal: true
require 'omniauth/strategies/oauth2'

module OmniAuth
  module Strategies
    class Box < OmniAuth::Strategies::OAuth2
      option :name, 'box'

      option :client_options, {
        site:          'https://api.box.com/2.0',
        authorize_url: 'https://api.box.com/oauth2/authorize',
        token_url:     'https://api.box.com/oauth2/token'
      }

      uid { raw_info['id'] }

      info do
        {
          name: raw_info['name'],
          email: raw_info['email']
        }
      end

      extra do
        {
          'raw_info' => raw_info
        }
      end

      def raw_info
        @raw_info ||= access_token.get('users/me').parsed
      end
    end
  end
end
