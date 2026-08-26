# frozen_string_literal: true
module FsApi
  module Auth
    class BaseAuthenticator
      def authenticate
      end

      private

      def raise_token_expired_error
        raise AuthException.new(:access_token_expired, 401)
      end

      def raise_access_denied_error
        raise AuthException.new(:access_denied, 403)
      end
    end

    class AuthException < StandardError
      attr_reader :status, :code, :msg_hash

      def initialize(code, status, msg_hash = {})
        @status = status
        @code = code
        @msg_hash = msg_hash
      end
    end
  end
end
