# frozen_string_literal: true

require 'jwt'
require 'openssl'
require_relative 'constants'

module Citadel
  class Client
    include Constants

    # Create a new mapping
    def create_mapping(params)
      required_params = %i[targetShell tenantId tenantDomain accountPlan product]
      validate_required_params(params, required_params)
      make_request(:post, '/mappings', params)
    end

    # Update an existing mapping
    def update_mapping(mapping_id, params)
      make_request(:patch, "/mappings/#{mapping_id}", params)
    end

    # Get a specific mapping
    def get_mapping_by_tenant_id(tenant_id)
      make_request(:get, "/mappings", nil, { tenantId: tenant_id })
    end

    # Delete a mapping
    def delete_mapping(mapping_id)
      make_request(:delete, "/mappings/#{mapping_id}")
    end

    private

    def make_request(method, path, params = nil, query_params = nil)
      url = "#{BASE_URL}#{path}"
      CitadelProxy.new(
        request_method: method,
        url: url,
        headers: headers,
        body: params,
        params: query_params,
        handler_type: :citadel
      ).call
    rescue => e
      Rails.logger.error("Error occurred citadel API request : #{e.message} *** backtrace: #{e.backtrace}")
      raise e
    end

    def headers
      {
        'Authorization' => "Bearer #{generate_jwt_token}",
        'Content-Type' => 'application/json',
        'X-FWI-Client-ID' => SERVICE_NAME
      }
    rescue => e
      Rails.logger.error("Failed to build headers: #{e.message} *** backtrace: #{e.backtrace}")
      raise e
    end

    def validate_required_params(params, required_params)
      missing_params = required_params.select { |param| params[param].nil? || params[param].to_s.empty? }
      return if missing_params.empty?
      raise ArgumentError, "Missing required parameters: #{missing_params.join(', ')}"
    end

    def generate_jwt_token
      current_time = Time.now.to_i

      payload = {
        iat: current_time,
        exp: current_time + TOKEN_EXPIRY_TIME.to_i,
        user_id: USER_ID,
        product: SERVICE_NAME,
        account_id: ACCOUNT_ID
      }

      headers = {
        alg: ALGORITHM,
        typ: 'JWT',
        kid: JWT_KID
      }

      JWT.encode(payload, private_key, ALGORITHM, headers)
    rescue => e
      Rails.logger.error("Failed to generate JWT token: #{e.message} *** backtrace: #{e.backtrace}")
      raise e
    end

    def private_key
      @private_key ||= generate_private_key_from_public
    end

    def generate_private_key_from_public
      private_key_pem = File.read('config/cert/citadel_private_key.pem')
      OpenSSL::PKey::RSA.new(private_key_pem)
    rescue => e
      Rails.logger.error("Failed to load private key: #{e.message} *** backtrace: #{e.backtrace}")
      raise e
    end
  end
end
