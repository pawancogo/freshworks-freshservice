# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module UserField
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[filter_component_meta_fields].freeze
      end

      def itsm_filter_component_meta_fields
        Users::Services::ConditionFilters::FieldsData::Constants::USER_ASSOCIATION_FIELDS
      end

      def msp_filter_component_meta_fields
        Users::Services::ConditionFilters::FieldsData::Constants::MSP_SUPPORTED_USER_ASSOCIATION_FIELDS
      end
    end
  end
end
