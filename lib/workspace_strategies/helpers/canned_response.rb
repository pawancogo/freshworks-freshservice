# frozen_string_literal: true
module WorkspaceStrategies
  module Helpers
    module CannedResponse
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[workspace_accessible? item_scoped_workspace_ids accessible_ws preload_associations default_ws_id_param].freeze
      end

      def msp_workspace_accessible?(current_workspace)
        current_workspace.present?
      end

      def itsm_workspace_accessible?(current_workspace)
        current_workspace.present? && !current_workspace.global_workspace?
      end

      def itsm_item_scoped_workspace_ids(workspace_ids)
        workspace_ids
      end

      def msp_item_scoped_workspace_ids(workspace_ids)
        ([::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] + workspace_ids).uniq
      end

      def itsm_accessible_ws(current_user)
        current_user.user_workspaces_exclude_global(:manage_tickets).map(&:display_id)
      end

      def msp_accessible_ws(current_user)
        accessible_ws = current_user.user_workspaces(:manage_tickets).map(&:display_id)
        return accessible_ws << ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID if Account.current.msp_client_acl?
        accessible_ws
      end

      def itsm_preload_associations
        [:folder, :helpdesk_accessible]
      end

      def msp_preload_associations
        [:folder, :helpdesk_accessible, :workspace]
      end

      def itsm_default_ws_id_param
        ::Workspace.primary_workspace_display_id
      end

      def msp_default_ws_id_param
        ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      end
    end
  end
end
