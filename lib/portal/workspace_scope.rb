# frozen_string_literal: true
# rubocop:disable Cop/CopDisableFinder, Style/ClassAndModuleChildren
module Portal::WorkspaceScope
  extend ActiveSupport::Concern

  included do
    strategic_scope :from_portal_workspaces

    scope :from_portal_workspaces_itsm, -> {
      return all if !Account.current.esm_multiple_portals_itsm? || Account.current.msp_enabled?
      return all if Portal.current_or_main.all_workspaces_mapped?
      where(workspace_id: Portal.current_or_main.workspace_display_ids)
    }
  end
end
# rubocop:enable Cop/CopDisableFinder, Style/ClassAndModuleChildren
