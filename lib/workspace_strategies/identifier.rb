# frozen_string_literal: true
require 'freshservice_sdk'

module WorkspaceStrategies
  class Identifier < FreshserviceSdk::WorkspaceStrategies::Identifier

    private

    def global_workspace_id
      [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
    end

    def all_workspace_ids
      Account.current.workspaces_from_cache_by_display_ids.keys
    end

    def local_workspace_ids
      all_workspace_ids - global_workspace_id
    end
  end
end
