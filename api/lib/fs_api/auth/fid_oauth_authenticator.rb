# frozen_string_literal: true
module FsApi
  module Auth
    class FidOauthAuthenticator < BaseAuthenticator
      attr_reader :auth_header, :path, :method

      ALLOWED_SCOPES = API_OAUTH_SCOPES.values.flat_map { |actions| actions.values.flatten }
      FID_OAUTH_TOKEN_FORMAT = 'fwoauth_'.freeze
      API_V2_NAME_SPACE = "/api/v2".freeze
      ID_PLACEHOLDER = '[id]'.freeze

      def initialize(auth_header, request_path, request_method)
        @auth_header = auth_header
        @path = clean_path(request_path)
        @method = request_method
      end

      def authenticate
        begin
          Rails.logger.info("Authenticate with Fresh ID Oauth Token")
          auth_token = auth_header.split(' ')[1]
          token = auth_token.split(FID_OAUTH_TOKEN_FORMAT)[1]
          raise_token_invalid_error("The access token provided is invalid") if token.blank?
          headers_hash = AuthHelper.get_decoded_jwt_token(token)
          Rails.logger.debug("set user from oauth token: #{headers_hash}")
          jwt_valid = AuthHelper.validate_fid_oauth_token(token, headers_hash)
          oauth_validation(jwt_valid[0])
        rescue JWT::VerificationError
          raise_token_invalid_error("The access token provided is invalid because of invalid signature")
        rescue JWT::ExpiredSignature
          raise_token_expired_error
        rescue FsApi::Auth::AuthException
          raise
        rescue => e
          Rails.logger.error("Error while authenticating - #{e.message} for oauth FreshId token validation")
          raise_token_invalid_error("The access token provided is invalid")
        end
      end

      private

      def oauth_validation(token_hash)
        raise_token_invalid_error("The access token provided is invalid") unless token_hash.present? && scopes_validation(token_hash)
        Rails.logger.info("Oauth token validate status: Success, fid_usr_id: #{token_hash['sub']}")
        curr_user = AuthHelper.get_user_by_fid_uid(token_hash['sub'])
        raise_access_denied_error unless curr_user
        curr_user
      end

      def validate_api_scopes(current_scopes, path, method)
        required_scopes = get_required_scopes(path, method)
        Rails.logger.debug("Reqd Scopes: #{required_scopes.inspect}")
        required_scopes.present? && (required_scopes - current_scopes).empty?
      end

      def get_required_scopes(path, method)
        return [] if path.blank? || method.blank?
        controller_scopes = API_OAUTH_SCOPES[path] || {}
        action_scopes = controller_scopes[method] || []
        action_scopes
      end

      def received_invalid_scopes?(received_scopes)
        fs_scopes = received_scopes.select { |scope| scope.start_with?("freshservice.") }
        (fs_scopes - ALLOWED_SCOPES).any?
      end

      def scopes_validation(token_hash)
        raise_token_invalid_error("The specified account is not part of the organization") and return unless AuthHelper.valid_organisation?(token_hash['organisation_domain'])
        raise_token_invalid_error("The access token provided is invalid because of invalid scopes") and return if received_invalid_scopes?(token_hash['scope'])
        raise_access_denied_error and return unless validate_api_scopes(token_hash['scope'], path, method)
        true
      end

      def raise_token_invalid_error(error_msg)
        raise AuthException.new(:access_token_invalid, 401, { message: error_msg })
      end

      def clean_path(path)
        url_without_v2 = path.delete_prefix(API_V2_NAME_SPACE)
        url_without_v2 = url_without_v2.chop if url_without_v2.end_with?('/')
        index = url_without_v2.index('?')
        path_without_params = index ? url_without_v2[0...index] : url_without_v2
        path_without_params.gsub(/\d+/, ID_PLACEHOLDER)
      end
    end
  end
end
