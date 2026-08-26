# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module LookupField
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[location_hierarchy_search? scoped_to_workspace?].freeze
      end

      def itsm_location_hierarchy_search?
        true
      end

      def msp_location_hierarchy_search?
        false
      end

      # this will determine whether we need to pass workspace_id to the lookup field.
      # for ITSM, we don't need to pass workspace_id to the lookup field.
      def itsm_scoped_to_workspace?
        false
      end

      # for MSP, we need to pass workspace_id to the lookup field for client specific lookups.
      def msp_scoped_to_workspace?
        true
      end
    end
  end
end
