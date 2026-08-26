# frozen_string_literal: true

# This module is responsible for managing the proxy service for Device42.
# It includes the Constants module and initializes the proxy service with
# specific parameters, endpoint, method, and options.
# The perform method is responsible for making the request to the Device42 API
# using the ServiceHelpers::Device42ServiceClient.
# The header method constructs the necessary headers for the request,
# including authorization and content type.
# The secret method retrieves the service secret for Device42.
# The api_type method determines the API type based on current context.
# The current_account and current_workspace methods retrieve the current
# account and workspace respectively.
module Itam
  module AuthGateway
    module Device42Core
      class ProxyService
        include  Itam::Constants

        def initialize(args, endpoint, meth, headers = {}, options = {})
          @params = args
          @endpoint = endpoint
          @method = meth
          @headers = headers
          @options = options
        end

        def perform
          ServiceHelpers::Device42ServiceClient.new(header, @params, @method, "#{ITAM_CONFIG['endpoint']}#{@endpoint}", :device42).make_request
        end

        private

        def header
          {
            'Content-Type' => 'application/json',
            'X-Request-Id' => Thread.current[:message_uuid],
            'X-Forwarded-For' => Thread.current[:client_ip],
            'Authorization' => "Bearer #{JwtHelper.generate_jwt(secret: secret)}"
          }.merge(@headers || {})
        end

        def secret
          AuthHelper.get_service_secret(:itam_service)
        end
      end
    end
  end
end
