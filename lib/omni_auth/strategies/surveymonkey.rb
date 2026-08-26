module OmniAuth
  module Strategies
    class Surveymonkey < OmniAuth::Strategies::OAuth2

      configure url: 'https://www.surveymonkey.com/oauth/authorize'
      args [:client_id, :client_secret]

      option :client_options, {
        site:          'https://api.surveymonkey.com',
        authorize_url: 'https://api.surveymonkey.com/oauth/authorize',
        token_url:     'https://api.surveymonkey.com/oauth/token'
      }

      option :authorize_options, [:state]

      def callback_phase
        super
      end

    end
  end
end