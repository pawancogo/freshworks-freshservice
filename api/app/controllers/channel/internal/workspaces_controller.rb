# frozen_string_literal: true

module Channel
  module Internal
    class WorkspacesController < Admin::WorkspacesController
      include Channel::Internal::InternalServicesConcern
      skip_before_action :load_object, only: [:fetch_workspaces]
      before_action :validate_fetch_params, only: [:fetch_workspaces]
      skip_before_action :check_restricted_privilege, only:[:agent_groups]
      skip_before_action :can_access_workspace_agents, only:[:agents]


      def index
        render_view(WorkspaceBlueprint, @items, :ok, view: :basic_info, root: :workspaces)
      end

      def show
        @response_data = WorkspaceBlueprint.render_as_json(@item, view: :public_api_v2, root: :workspace)
        render '/response'
      end

      def fetch_workspaces
        view_name = determine_view_name
        @response_data = WorkspaceBlueprint.render_as_hash(fetch_by_ids, { view: view_name, root: :workspaces })
        render '/response'
      end

      private

      def load_objects
        # user context is sent from D42 service. If user context is present, returning only workspaces agent is part of.
        items = user_context? ? fetch_accessible_workspaces : scoper
        @items = paginate_items(items)
      end

      def fetch_accessible_workspaces
        Account.current.workspaces.all_workspaces.where(display_id: accessible_workspace_ids_for_agent)
      end

      def accessible_workspace_ids_for_agent
        cached_workspace_ids = User.current.accessible_workspace_ids
        all_workspaces = Account.current.workspaces_from_cache
        combined_workspaces = all_workspaces.select do |workspace|
          (cached_workspace_ids.include?(workspace.display_id) && (workspace.active? || workspace.draft? || workspace.inactive?))
        end
        workspace_ids = combined_workspaces.map(&:display_id) - [Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID]
        workspace_ids
      end

      def user_context?
        request.headers['run-as-user'].present?
      end

      def determine_view_name
        params[:field_name].present? ? :channel_api_workflow_workspace : :public_api_v2
      end

      def load_object
        @item = scoper.visible.find_by(display_id: params[:id])
        log_and_render_404 and return if @item.blank?
      end

      def scoper
        current_account.workspaces
      end

      def fetch_by_ids
        if params[:field_name].present? && params[:field_name] == 'id'
          ids = params[:ids].split(',')
          ids.present? ? scoper.visible.where(id: ids) : []
        else
          ids = params[:ids].split(',')
          ids.present? ? scoper.visible.where(display_id: ids) : []
        end
      end

      def validate_field_name_param
        super if params[:field_name].present?
      end
    end
  end
end
