# frozen_string_literal: true
require 'omniauth-oauth2'
module OmniAuth
  module Strategies
    class WorkflowMax < OmniAuth::Strategies::OAuth2
      option :name, :workflow_max
      option :client_options, {
        site: 'https://api.xero.com/connections',
        authorize_url: 'https://login.xero.com/identity/connect/authorize',
        token_url: 'https://identity.xero.com/connect/token'
      }
      option :provider_ignores_state, true

      def authorize_params
        super.tap do |params|
          params[:scope] = 'openid offline_access workflowmax'
          params[:state] = request.params['state']
        end
      end

      uid { raw_info['id'] }

      info do
        raw_info
      end

      extra do
        {
          'raw_info' => raw_info
        }
      end
      def raw_info
        @raw_info ||= access_token.get('https://api.xero.com/connections/me/').parsed
        return @raw_info.inject(:merge)
      end
    end
  end
end
