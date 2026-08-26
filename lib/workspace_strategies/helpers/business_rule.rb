# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module BusinessRule
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[meta_fields include_workspace_details? show_requested_parent_fields? show_service_request_rules?].freeze
      end

      def itsm_meta_fields
        ItilBusinessRule::Constants::META_FIELDS | ItilBusinessRule::Constants::LOOKUP_FIELDS
      end

      def msp_meta_fields
        ItilBusinessRule::Constants::META_FIELDS | ItilBusinessRule::Constants::LOOKUP_FIELDS | ItilBusinessRule::Constants::MSP_SUPPORTED_META_FIELDS
      end

      def itsm_include_workspace_details?
        false
      end

      def msp_include_workspace_details?
        Workspace.current.global_workspace?
      end

      def itsm_show_requested_parent_fields?
        !::Workspace.current.global_workspace? && Account.current.features_included?(:service_catalog)
      end

      def msp_show_requested_parent_fields?
        Account.current.features_included?(:service_catalog)
      end

      def itsm_show_service_request_rules?
        !::Workspace.current.global_workspace? && Account.current.features_included?(:service_catalog)
      end

      # MSP_ENV: Service request rules are not supported in MSP as of now
      # TODO: Remove this once the respective business rules changes are made and use the same condition as itsm_show_service_request_rules?
      def msp_show_service_request_rules?
        false
      end
    end
  end
end
