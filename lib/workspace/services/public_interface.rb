# frozen_string_literal: true

# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
module Workspace::Services
  class PublicInterface
    def active_workspaces_for_admin(current_account: Account.current, current_workspace: Workspace.current)
      workspaces_cache = current_account.workspaces_from_cache
      if current_workspace && current_workspace.global_workspace?
        workspaces_cache.where.not(state: Workspace::WORKSPACE_STATE[:archived]).pluck(:display_id)
      else
        global_workspace = workspaces_cache.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        [global_workspace&.display_id, current_workspace.try(:display_id)].compact
      end
    end

    def load_multiple_workspaces(workspace_ids:, current_account: Account.current)
      current_account.workspaces_from_cache.where(display_id: workspace_ids)
    end

    def workspace_choices_for_business_rules(current_account: Account.current, filter_type: nil)
      workspaces = visible_workspaces.where.not(display_id: Users::Services::PublicInterface.new.unaccessible_workspace_ids)
      workspaces = non_business_workspaces(workspaces) if filter_type == :non_business_workspaces
      workspaces.each_with_object({}) { |ws, hsh| hsh[ws.display_id] = RailsFullSanitizer.sanitize(ws.name) }
    end

    private

    def visible_workspaces(current_account: Account.current)
      current_account.workspaces.visible
    end

    def non_business_workspaces(workspaces)
      Workspace.fetch_non_business_workspaces(workspaces)
    end
  end
end
# rubocop:enable Style/ClassAndModuleChildren, Cop/CopDisableFinder
