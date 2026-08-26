# frozen_string_literal: true

module Ams
  class WorkspaceService
    include Constants

    def create_workspace(args)
      set_current_workspace(args[:workspace_id])
      CreateWorkspaceService.new.perform
      add_alert_management_feature
    end

    def delete_workspace(args)
      @response = ProxyService.new({}, workspace_url(args[:workspace_id]), :DELETE, args).perform
    end

    def update_workspace(args)
      @response = ProxyService.new({ workspace: payload(args) }, workspace_url(args[:workspace_id]), :PUT, args).perform
    end

    def sync_workspace(_args)
      SyncAccountService.new.perform
      add_alert_management_feature
    end

    private

    def add_alert_management_feature
      Account.current.features.alert_management.create unless Account.current.features_included?(:alert_management)
      Account.current.clear_account_features_cache
    end

    def workspace_url(ams_workspace_id)
      "#{CHANNEL_ENDPOINTS[:workspace]}/#{ams_workspace_id}"
    end

    def payload(attributes)
      { state: attributes[:state] }
    end

    def set_current_workspace(workspace_id)
      Account.current.workspaces_from_cache_by_display_ids[workspace_id].make_current
    end
  end
end
