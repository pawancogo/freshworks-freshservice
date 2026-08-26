# frozen_string_literal: true
module WorkspaceService
  class WorkspacesService < BaseService
    include WorkspaceHelper

    def entity
      ItsmWorkspace
    end

    def validator
      WorkspaceValidation
    end

    def post_save_actions(item, params)
      associate_workspace_admins(item, params)
      update_account_additional_settings(false) if Account.current.workspaces_from_cache.length == ::Workspace::MULTI_WORKSPACE_LENGTH
      update_user_workspace_preferences(item.display_id)
    end

    def post_update_actions(item, params)
      archive_ws_sandbox(item, params) if Account.current.has_sandbox?
      enable_single_workspace_mode if params[:state].eql?(Workspace::WORKSPACE_STATE[:archived])
    end

    def scoper
      current_account.itsm_workspaces
    end

    def transform_params(params, action, item = nil)
      params.tap do |p|
        if action == "create"
          p[:workspace_strategy_attributes] = {
            strategy_type: WorkspaceStrategy.strategy_types[:workspace],
            meta_data: {}
          }
        end
      end
    end

    def transform_before_validation(params, _action)
      params.tap do |p|
        p[:name] = RailsFullSanitizer.sanitize(params[:name].strip) if params.include?(:name)
        p[:description] = RailsFullSanitizer.sanitize(params[:description].strip) if params.include?(:description) && params[:description].present?
      end
      params
    end

    def fetch_view
      Current.private_api? ? :private_api : :public_api_v2
    end

    def label
      'Workspace'
    end
  end
end
