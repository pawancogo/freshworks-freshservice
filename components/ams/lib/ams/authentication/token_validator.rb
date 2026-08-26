# frozen_string_literal: true

module Ams
  module Authentication
    class TokenValidator
      def initialize(auth_data)
        @token = auth_data
      end

      def validate
        decoded_token && validate_account?
      end

      private

      def decoded_token
        @_decoded_token ||= JWT.decode(@token, Ams.account_config.config[:secret])[0]
      rescue JWT::DecodeError
        false
      end

      def validate_account?
        ::Account.current.id == decoded_token['fs_account_id'].to_i &&
            Ams.account_config.config[:ams_account_id] == decoded_token['ams_account_id']
      end
    end
  end
end
