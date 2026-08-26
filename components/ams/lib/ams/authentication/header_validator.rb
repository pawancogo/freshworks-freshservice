# frozen_string_literal: true

module Ams
  module Authentication
    class HeaderValidator
      AUTH_TYPE = 'TOKEN'

      def initialize(request)
        @headers = request.headers
      end

      def validate
        header_valid? && TokenValidator.new(auth_token).validate
      end

      private

      def header_valid?
        @headers['Authorization'].present? &&
          auth_type.casecmp?(AUTH_TYPE)
      end

      def auth_type
        auth_data.first
      end

      def auth_token
        { token: auth_data.last}
      end

      def auth_data
        @auth_data ||= @headers['Authorization'].split(' ')
      end
    end
  end
end
