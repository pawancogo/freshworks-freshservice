require 'omniauth/strategies/oauth2'

module OmniAuth
  module Strategies
    class Office365 < OmniAuth::Strategies::OAuth2

      option :name, 'office365'

      option :client_options, {
        site: 'https://login.microsoftonline.com',
        authorize_url: 'https://login.microsoftonline.com/common/oauth2/v2.0/authorize',
        token_url: 'https://login.microsoftonline.com/common/oauth2/v2.0/token'
      }

      option :provider_ignores_state, true

      def authorize_params
        super.tap do |params|
          params[:scope] = "openid email profile offline_access Calendars.ReadWrite Calendars.ReadWrite.Shared User.Read"
          params[:state] = request.params["state"]
        end
      end

      uid { raw_info["Id"] }

      info do
        {
          :email => raw_info["EmailAddress"],
          :display_name => raw_info["DisplayName"]
        }
      end

      extra do
        {
          "raw_info" => raw_info
        }
      end

      def raw_info
        @raw_info ||= access_token.get("https://graph.microsoft.com/v1.0/me").parsed
      end
      
    end
  end
end