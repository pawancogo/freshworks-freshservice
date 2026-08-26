# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module Ember
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[ws_url_supported_modules].freeze
      end

      COMMON_WS_URL_SUPPORTED_MODULES = %w(custom_objects sandbox surveys manage-translation policies-rules status-page alert-integrations alert-rules alert-grouping oncall-schedules business_rules requester_groups).freeze
      MSP_WS_URL_SUPPORTED_MODULES = %w(slack msteams).freeze
      # Add a new constant here ITSM_WS_URL_SUPPORTED_MODULES and include it in itsm_ws_url_supported_modules method
      # if there are any ITSM specific modules to be added in the future.

      private_constant :COMMON_WS_URL_SUPPORTED_MODULES, :MSP_WS_URL_SUPPORTED_MODULES

      def itsm_ws_url_supported_modules
        COMMON_WS_URL_SUPPORTED_MODULES
      end

      def msp_ws_url_supported_modules
        COMMON_WS_URL_SUPPORTED_MODULES + MSP_WS_URL_SUPPORTED_MODULES
      end
    end
  end
end
