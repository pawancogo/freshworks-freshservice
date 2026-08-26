# frozen_string_literal: true
require 'freshservice_sdk'

module WorkspaceStrategies
  module Scoper
    class AssociationScoper < FreshserviceSdk::WorkspaceStrategies::Scoper::AssociationScoper

      # Calls the association scope on the workspace for MSP mode
      #
      # @return [Object] the result of the scope call
      def active_record_scope_for_msp
        workspace.public_send(mod)
      end

      # Calls the account scope on the current account for ITSM mode
      #
      # @return [Object] the result of the scope call
      def active_record_scope_for_itsm
        Account.current.public_send(mod)
      end

      # Applies Elasticsearch filter for MSP mode
      #
      # @param fresh_query [String] the initial query string
      # @return [String] the modified query string with workspace ID filter
      def apply_es_filter_for_msp(fresh_query)
        fresh_query.nil? ? fresh_query = "workspace_id:#{workspace_id}" : fresh_query << " and workspace_id:#{workspace_id}"
        fresh_query
      end

      # Returns the fresh query for ITSM mode
      #
      # @param fresh_query [String] the initial query string
      # @return [String] the unmodified query string
      def apply_es_filter_for_itsm(fresh_query)
        fresh_query
      end
    end
  end
end
