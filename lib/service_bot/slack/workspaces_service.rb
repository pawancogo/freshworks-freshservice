# frozen_string_literal: true

module ServiceBot
  module Slack
    class WorkspacesService
      def initialize(params: {})
        @params = params.slice(:user_email)
      end

      def call
        ServiceBot::Slack::WorkspaceBlueprint.render_as_json( workspaces, { view: :workspaces, root: :workspaces })
      end

      def workspaces
        ServiceBot::Slack::WorkspaceResource.where(workspace_ids: workspace_ids)
      end

      private

      def workspace_ids
        realm_workspace_ids.filter_map { |item| item['realm_workspace_id'] if item['realm'] == 'slack' }
      end

      def realm_workspace_ids
        ServiceBot::Actions::Workspaces.new(params: @params).realm_workspace_ids
      end
    end
  end
end
