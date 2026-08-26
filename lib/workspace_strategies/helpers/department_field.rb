# frozen_string_literal: true
module WorkspaceStrategies
  module Helpers
    module DepartmentField
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[filter_keys].freeze
      end

      def itsm_filter_keys(active_fields)
        active_fields
      end

      def msp_filter_keys(active_fields)
        keys_to_reject = %i[prime_user_name head_name domain_names].freeze
        active_fields.reject { |field| keys_to_reject.include?(field.name.to_sym) & field.default? }
      end
    end
  end
end
