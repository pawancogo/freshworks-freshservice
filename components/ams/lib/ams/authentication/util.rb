# frozen_string_literal: true

module Ams
  module Authentication
    module Util
      AUTH_TYPE = 'TOKEN'

      def authenticate_request
        header_valid? &&
        TokenValidator.new(auth_token).validate || unauthorized
      end

      private

      def header_valid?
        headers['Authorization'].present? &&
          auth_type.casecmp?(AUTH_TYPE)
      end

      def auth_type
        auth_data.first
      end

      def auth_token
        { token: auth_data.last}
      end

      def auth_data
        @auth_data ||= headers['Authorization'].split(' ')
      end

      def headers
        @headers ||= request.headers
      end
    end
  end
end
