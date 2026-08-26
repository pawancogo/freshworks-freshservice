# frozen_string_literal: true
module IntelligentAssignment
  module RouteIq
    module Gateway
      class Service
        attr_reader :endpoint, :method, :payload, :gateway_config, :options

        PRIVATE_KEY = OpenSSL::PKey::RSA.new(File.read('config/cert/route_iq_private.pem'))
        def initialize(endpoint:, method:, payload: {}, gateway_config: Gateway::Config.new, options: {})
          @endpoint = endpoint
          @method = method
          @payload = payload
          @options = options.with_indifferent_access || {}
          @gateway_config = gateway_config
        end

        def perform
          perform_with_rescue { gateway_config.service_helpers.new(build_headers, payload.to_json, method, url, :route_iq).make_request }
        end

        private

        def url
          "#{gateway_config.route_iq_config[:endpoint]}/#{endpoint}"
        end

        def build_headers
          {
            'authorization' => "Bearer #{build_iam_jwt}",
            'X-FW-ORIGINAL-DOMAIN' => current_account_domain,
            'Content-Type' => 'application/json',
          }
        end

        def build_iam_jwt
          payload = {
            iss: gateway_config.app_name.downcase,
            iat: Time.now.to_i,
            exp: (Time.now.to_i + gateway_config.token_expiry_time),
            account_domain: current_account_domain,
            account_id: current_account_id.to_s,
            user_id: current_user_id.to_s,
            product: gateway_config.app_name.downcase,
            privileges: current_user_privileges
          }
          headers = { kid: 'channel' }
          JWT.encode(payload, PRIVATE_KEY, 'RS256', headers)
        end

        def perform_with_rescue
          yield
        rescue => e
          IntelligentAssignment::Logger.log_error(exception: e, current_account_id: current_account_id)
          raise e
        end

        def current_account_id
          @current_account_id ||= gateway_config.current_account&.id || options[:account_id]
        end

        def current_account_domain
          @current_account_domain ||= gateway_config.current_account&.full_domain || options[:account_domain]
        end

        def current_user_id
          @current_user_id ||= gateway_config.current_user&.id || options[:user_id]
        end

        def current_user_privileges
          @current_user_privileges ||= gateway_config.current_user ? IntelligentAssignment::Privileges.for(gateway_config.current_user) : options[:user_privileges]
        end
      end
    end
  end
end
