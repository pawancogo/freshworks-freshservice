# frozen_string_literal: true

module ServiceBot
  module Msteams
    # Service class to fetch MS Teams tenants accessible to a specific user
    # Used in MSP mode to return only tenants the user has access to
    class TenantService
      # Initializes the service with user parameters
      #
      # @param params [Hash] parameters hash
      # @option params [String] :user_email email of the user to fetch tenants for
      def initialize(params: {})
        @params = params.slice(:user_email)
      end

      # Returns MS Teams tenant resources for the user's accessible tenants
      # Fetches tenant IDs from Freshchannel and returns corresponding tenant resources
      #
      # @return [Array<ServiceBot::Msteams::TenantResource>] array of tenant resources
      def tenants
        ServiceBot::Msteams::TenantResource.where(tenant_ids: tenant_ids)
      end

      private

      # Extracts MS Teams tenant IDs from the user's realm workspace list
      #
      # @return [Array<String>] array of tenant IDs (UUIDs)
      def tenant_ids
        realm_workspace_ids.filter_map { |item| item['realm_workspace_id'] if item['realm'] == 'ms_teams' }
      end

      # Fetches all realm workspace IDs from Freshchannel for the user by user_email
      #
      # @return [Array<Hash>] array of realm workspace hashes with 'realm' and 'realm_workspace_id' keys
      def realm_workspace_ids
        ServiceBot::Actions::Workspaces.new(params: @params).realm_workspace_ids
      end
    end
  end
end
