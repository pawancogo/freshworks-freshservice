# frozen_string_literal: true

module Channel
  module FidInterserviceAuth
    extend ActiveSupport::Concern
    include Itil::ServiceAuth
    FID_AUTHENTICATED_HEADER = 'X-FW-FID-AUTHENTICATED'

    included do
      prepend_before_action :validate_fid_audience, if: :fid_authenticated_request?
    end

    private

    def api_current_user
      return super unless fid_authenticated_request?
      return @current_user if defined?(@current_user)
      @current_user = Account.current.system_user_from_cache
    end

    def fid_authenticated_request?
      request.headers[FID_AUTHENTICATED_HEADER] == 'true'
    end

    def validate_fid_audience
      token = extract_bearer_token
      render_request_error(:invalid_credentials, 401) and return if token.blank?

      payload = decode_token_payload(token)
      render_request_error(:invalid_credentials, 401) and return if payload.blank?

      aud_service = payload['aud_service']
      expected_product_id = FRESH_ID_V2_CONFIG[:product_id].to_s

      return if aud_service.is_a?(Array) && aud_service.map(&:to_s).include?(expected_product_id)

      Rails.logger.error("FID Auth: Audience mismatch. Expected: #{expected_product_id}, Got: #{aud_service}")
      render_request_error(:fid_audience_mismatch, 401) and return
    end

    def decode_token_payload(token)
      JSON.parse(jwt_decode64(token.split('.')[1]))
    rescue StandardError => e
      Rails.logger.error("FID Auth: Failed to decode token payload - #{e.message}")
      nil
    end

    def extract_bearer_token
      token = request.headers['Authorization']
      AuthHelper.check_jwt_format(token)
    end
  end
end
