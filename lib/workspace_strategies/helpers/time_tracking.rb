# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module TimeTracking
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      include ::TimeTracking::Constants::TimeEntry

      private

      def allowed_keys
        @allowed_keys ||= %i[index_fields allowed_fields advanced_time_tracking mode].freeze
      end

      def msp_advanced_time_tracking
        true
      end

      def itsm_advanced_time_tracking
        false
      end

      def msp_allowed_fields
        MSP_TIME_ENTRY_FIELDS
      end

      def itsm_allowed_fields
        ESM_TIME_ENTRY_FIELDS
      end

      def msp_mode(mode)
        mode.eql?(:msp)
      end

      def itsm_mode(mode)
        mode.eql?(:itsm)
      end
    end
  end
end
