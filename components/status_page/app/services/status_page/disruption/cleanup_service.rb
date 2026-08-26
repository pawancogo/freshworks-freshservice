# frozen_string_literal: true

module StatusPage
  module Disruption
    # Service class for having common code to clean up status page references in tickets & maintenance windows.
    class CleanupService < ApplicationService
      # Initializes a new instance of CleanupService.
      #
      # @param workspace_id [String, nil] The ID of the workspace. When nil, the cleanup will be done for all tickets/maintenance windows in the current account.
      def initialize(workspace_id: nil)
        @workspace_id = workspace_id
      end

      # Nullifies the status page reference ID for tickets/maintenance windows based on `current_context_items`
      def call
        return unless current_context

        # Intentionally using `update_all` as we don't need callbacks to be executed.
        current_context_items.where.not(condition).in_batches(of: BATCH_SIZE) do |items|
          items.update_all(condition)
        end
      end

      private

      BATCH_SIZE = 300

      private_constant :BATCH_SIZE

      attr_reader :workspace_id

      # Retrieves the current context based on the provided workspace ID and account settings.
      #
      # @return [Account, Workspace, nil] The current context, either a workspace or the current account.
      def current_context
        @current_context ||= (workspace_id.present? ? current_account.workspaces_from_cache_by_display_ids[workspace_id] : current_account)
      end
    end
  end
end
