# frozen_string_literal: true
module SkillCore
  module RouteIq
    module Gateway
      class Service
        attr_reader :endpoint, :method, :payload, :gateway_config
        PRIVATE_KEY = OpenSSL::PKey::RSA.new(File.read('config/cert/route_iq_private.pem'))

        def initialize(endpoint:, method:, payload: {}, gateway_config: Gateway::Config.new)
          @endpoint = endpoint
          @method = method
          @payload = payload
          @gateway_config = gateway_config
        end

        def perform
          response = gateway_config.service_helpers.new(build_headers, payload.to_json, method, url, :route_iq).make_request
          Gateway::Response.new(status: 200, body: response)
        rescue RestClient::ExceptionWithResponse => e
          Gateway::Response.new(status: e.response.code, body: e.response.body, error: e)
        rescue RestClient::Exception, SocketError => e
          Gateway::Response.new(status: 500, body: e.response.body, error: e)
        end

        private

        def url
          base_url = gateway_config.route_iq_config[:endpoint]
          channel_path = ::SkillCore::Constants::BASE_CHANNEL_URL % { path: endpoint }
          "#{base_url}/#{channel_path}"
        end

        def build_headers
          {
            'authorization' => "Bearer #{build_iam_jwt}",
            'X-FW-ORIGINAL-DOMAIN' => gateway_config.current_account.full_domain,
            'X-Request-Id' => Thread.current[:message_uuid],
            'X-Forwarded-For' => Thread.current[:client_ip],
            'Content-Type' => 'application/json',
          }
        end

        def build_iam_jwt
          payload = {
            iss: gateway_config.app_name.downcase,
            iat: Time.now.to_i,
            exp: (Time.now.to_i + gateway_config.token_expiry_time),
            account_domain: gateway_config.current_account.full_domain,
            account_id: gateway_config.current_account.id.to_s,
            user_id: gateway_config.current_user.id.to_s,
            product: gateway_config.app_name.downcase,
            privileges: SkillCore::Privileges.for(gateway_config.current_user)
          }
          headers = { kid: 'channel' }
          JWT.encode(payload, PRIVATE_KEY, 'RS256', headers)
        end
      end
    end
  end
end
