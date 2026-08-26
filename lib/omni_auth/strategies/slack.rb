require 'omniauth/strategies/oauth2'

module OmniAuth
  module Strategies
    class Slack < OmniAuth::Strategies::OAuth2
      option :name, 'slack'

      option :authorize_options, [:scope,:team]

      option :provider_ignores_state, true

      def authorize_params
        super.tap do |params|
          params[:scope] = "commands,bot,channels:read,chat:write:bot,identify,groups:read,im:write,im:history,users:read,im:read,team:read,users:read.email"
          %w[team].each do |v|
            if request.params[v]
              params[v.to_sym] = request.params[v]
              params[:scope].slice! "commands,bot,"
            end
          end
          params[:state] = request.params["state"]
        end
      end

      option :client_options, {
        site: 'https://slack.com',
        authorize_url: 'https://slack.com/oauth/authorize',
        token_url: 'https://slack.com/api/oauth.access'
      }

      def full_host
        AppConfig['integrations_url'][Rails.env]
      end

      extra do 
        {
          raw_info: {
            bot_info: bot_info
          }
        }
      end

      def bot_info
        return {} unless access_token.params.key? 'bot'
        access_token.params['bot']
      end
    end
  end
end