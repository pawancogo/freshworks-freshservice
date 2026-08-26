# frozen_string_literal: true

module Csat
  class TokenValidator
    def initialize(auth_data)
      @token = auth_data
    end

    def validate
      decoded_token && validate_account?
    end

    def get_value(key)
      decoded_token[key]
    end

    def get_payload_value(key)
      payload_object[key]
    end

    private

    def decoded_token
      @_decoded_token ||= JWT.decode(@token, SURVEY_SERV_CONFIG[:client_secret], 'HS512')[0]
    rescue JWT::DecodeError
      false
    end

    def validate_account?
      ::Account.current.id.eql?(account_id) && ::Account.current.organisation&.id.to_i.eql?(decoded_token['organisation_id'].to_i)
    end

    def account_id
      account_id = decoded_token['account_id'] || payload_object['product_tenant_id']
      account_id.to_i
    end

    def payload_object
      @_payload_object ||= JSON.parse(decoded_token['PAYLOAD'])
    rescue JSON::ParserError => e
      Rails.logger.error("Error occurred while parsing payload data from survey serv platform #{e.message}")
      {}
    end
  end
end
