# frozen_string_literal: true

module Channel
  module Iam
    class AiAgentsAuthenticationController < ApiApplicationController
      include Channel::Internal::InternalServicesConcern
      include Ams::AgentStudioJwtConcern

      skip_before_action :load_object, :check_account_state

      def authenticate
        @account = current_account
        set_response_headers
        @response_data = { message: 'Authentication successful' }
        render '/response'
      end

      private

      # Override api_current_user to force session-based auth.
      # When er_server_side_session_mgmt is enabled, the default flow
      # expects Heimdall headers which A3 Envoy does not provide.
      # This bypasses that restriction by loading the user directly from session.
      def api_current_user
        return @current_user if defined?(@current_user)
        # Match ApiApplicationController: set_user_from_session assumes current_user_session is non-nil
        # (see #record). Channel calls from A3/Envoy often have no browser session — avoid NoMethodError.
        if current_user_session
          set_user_from_session
        else
          @current_user = nil
        end
        render_request_error(:credentials_required, 401) unless @current_user
        @current_user
      end

      def set_response_headers
        response_headers.each do |header, value|
          response.headers[header] = value
        end
      end

      def response_headers
        {
          'Authorization' => "Bearer #{generate_jwt_token}",
          'x-fw-auth-account-id' => @account.id.to_s,
          'x-fw-auth-user-id' => @current_user.id.to_s,
          'x-fw-auth-domain' => @account.full_domain,
          'x-fwi-tenant-id' => 'freshservice',
          'x-fwi-tenant-account-id' => @account.id.to_s
        }
      end
    end
  end
end
