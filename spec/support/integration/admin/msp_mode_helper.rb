# frozen_string_literal: true

require_relative '../base_api_helper'

# MSP Mode Helper
#
# Provides helper methods for enabling/disabling MSP (Managed Service Provider)
# mode in integration tests. MSP mode converts the account from ITSM mode
# (departments) to MSP mode (companies). The underlying data model remains
# the same — only terminology and API response field visibility change.
#
# Endpoint (web controller — Itil::AccountSettingsController):
#   POST /itil/account_settings/enable_msp_plugin?esm=true   — Enable MSP mode
#   POST /itil/account_settings/disable_msp_plugin?esm=true  — Disable MSP mode
#   GET  /itil/account_settings/show_msp_details              — Show MSP details
#
# Prerequisites:
#   - Feature :msp_enable must be enabled on the account
#   - User must have :manage_account privilege
#   - Account must not have sandbox active
#   - esm=true parameter is required for JSON response
#
# Usage:
#   RSpec.describe 'MSP Conversion', type: :request do
#     include Integration::Admin::MspModeHelper
#
#     it 'enables MSP mode' do
#       enable_msp_mode(headers: auth_headers)
#       expect(response).to have_http_status(:ok)
#     end
#   end

module Integration
  module Admin
    module MspModeHelper
      include Integration::BaseApiHelper

      MSP_ENABLE_PATH  = '/itil/account_settings/enable_msp_plugin'
      MSP_DISABLE_PATH = '/itil/account_settings/disable_msp_plugin'
      MSP_DETAILS_PATH = '/itil/account_settings/show_msp_details'

      # Enable MSP mode on the current account.
      #
      # @param headers [Hash] HTTP headers (must include authentication cookie)
      # @return [Hash, nil] Parsed JSON response body ({ "success" => true })
      def enable_msp_mode(headers: {})
        post "#{MSP_ENABLE_PATH}?esm=true", headers: headers

        parse_response_body
      end

      # Enable MSP mode and raise on failure.
      #
      # @param headers [Hash] HTTP headers (must include authentication cookie)
      # @return [Hash, nil] Parsed JSON response body
      # @raise [RuntimeError] If the response status is not 200
      def enable_msp_mode!(headers: {})
        enable_msp_mode(headers: headers)
        parse_response_body!(expected_statuses: [200], resource_name: 'MSP enable')
      end

      # Disable MSP mode on the current account.
      #
      # @param headers [Hash] HTTP headers (must include authentication cookie)
      # @return [Hash, nil] Parsed JSON response body ({ "success" => true })
      def disable_msp_mode(headers: {})
        post "#{MSP_DISABLE_PATH}?esm=true", headers: headers

        parse_response_body
      end

      # Disable MSP mode and raise on failure.
      #
      # @param headers [Hash] HTTP headers (must include authentication cookie)
      # @return [Hash, nil] Parsed JSON response body
      # @raise [RuntimeError] If the response status is not 200
      def disable_msp_mode!(headers: {})
        disable_msp_mode(headers: headers)
        parse_response_body!(expected_statuses: [200], resource_name: 'MSP disable')
      end
    end
  end
end
