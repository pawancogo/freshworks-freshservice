# frozen_string_literal: true

module Ams
  module AgentStudioJwtConcern
    extend ActiveSupport::Concern

    PRODUCT = 'freshservice'
    JWT_EXPIRY_TIME = 1.hour
    ALGORITHM = 'RS256'

    private

    def jwt_payload
      {
        iss: PRODUCT,
        iat: current_time,
        exp: current_time + JWT_EXPIRY_TIME.to_i,
        product: PRODUCT,
        account_id: @account.id.to_s,
        account_domain: @account.full_domain,
        org_id: @account.organisation&.id.to_s || '',
        privileges: agent_studio_privileges,
        type: user_type,
        role: user_role,
        user_id: @current_user.id.to_s,
        user_email: @current_user.email,
        username: @current_user.name,
        org_user_id: @current_user.freshid_authorization&.uid.to_s
      }
    end

    def jwt_headers
      {
        typ: 'JWT',
        alg: ALGORITHM,
        kid: "#{PRODUCT}_v1"
      }
    end

    def private_key
      @_jwt_private_key ||= OpenSSL::PKey::RSA.new(File.read('config/cert/ai_agents_private.pem'))
    end

    def generate_jwt_token
      JWT.encode(jwt_payload, private_key, ALGORITHM, jwt_headers)
    end

    def current_time
      @current_time ||= Time.now.to_i
    end

    def user_type
      if @current_user.system_user?
        'system'
      elsif @current_user.agent?
        'agent'
      else
        'requester'
      end
    end

    def agent_studio_privileges
      (2**262).to_s
    end

    def user_role
      if @current_user.is_account_admin?
        'account_admin'
      elsif @current_user.play_god_admin?
        'play_god_admin'
      elsif @current_user.agent?
        'agent'
      else
        'requester'
      end
    end

    def headers
      {
        'Authorization' => "Bearer #{generate_jwt_token}",
        'x-fwi-tenant-account-id' => @account.id.to_s,
        'x-fwi-tenant-id' => PRODUCT,
        'Content-Type' => 'application/json'
      }
    end
  end
end
