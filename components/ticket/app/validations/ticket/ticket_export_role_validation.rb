# frozen_string_literal: true
module Ticket
  class TicketExportRoleValidation
    attr_reader :ws_filter

    def initialize(ws_filter)
      @ws_filter = ws_filter
    end

    def valid?
      validate_export_privilege
    end

    def privileged_ws_ids
      User.current.user_workspace_ids(:export_tickets)
    end

    private

    def validate_export_privilege
      return false if privileged_ws_ids.blank?
      validate_priv_ws
    end

    def ws_filter_hash
      Workspace.single_workspace_mode ? { value: Workspace.primary_workspace_display_id.to_s } : @ws_filter.first
    end

    def validate_priv_ws
      selected_ws_ids = ws_filter_hash[:value].to_s.split(',').map(&:to_i)
      # Allow if only global workspace is selected
      return true if selected_ws_ids.include?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      # Allow if any selected workspaces are privileged
      (selected_ws_ids & privileged_ws_ids).present?
    end
  end
end
