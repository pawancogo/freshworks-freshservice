# frozen_string_literal: true

module Admin
  module Freshid
    class LoginPolicyFetchService < ApplicationService
      def initialize(auth_response:)
        @auth_response = auth_response
      end

      def call
        fetch_auth_modes(auth_response.parsed_response['modules'])
        auth_modes
      end

      private

      attr_reader :auth_response

      def auth_modes
        @auth_modes ||= { password: false, magiclink: false, google: false, sso: false }
      end

      def fetch_auth_modes(authentications)
        authentications.each do |authentication_mode|
          next unless authentication_mode['enabled']

          if authentication_mode['type'].eql?('GOOGLE')
            auth_modes[:google] = true
          elsif authentication_mode['type'].eql?('PASSWORD')
            auth_modes[:password] = true
          elsif authentication_mode['type'].eql?('MAGICLINK')
            auth_modes[:magiclink] = true
          else
            auth_modes[:sso] = true
          end
        end
      end
    end
  end
end
