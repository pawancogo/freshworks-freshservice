# frozen_string_literal: true

module StatusPage
  module Migrations
    class AgentCreator < ApplicationService
      def initialize(name:, email:, role_id:, role: nil)
        @name = name
        @email = email
        @role = role
        @role_id = role_id
      end

      def call
        @user = UserCreateService.new({user_params: params[:user], agent_params: params[:agent]}).call
        raise StatusPage::Exceptions::ImportException.new("User signup failed for #{email}", self.class.name) unless @user

        @agent = @user.agent
        assign_role if role.present?
        @agent
      end

      private

      attr_reader :name, :email, :role, :role_id

      def params
        {
          user: {
            name: name,
            email: email,
            helpdesk_agent: true
          },
          agent: {
            occasional: true,
            skip_agent_create_admin_email: true
          }
        }
      end

      def assign_role
        workspace_priv = fetch_or_create_workspace_priv
        raise StatusPage::Exceptions::ImportException.new("Workspace privilege creation failed for #{@user.email}", self.class.name) if workspace_priv.nil?
        ::Agents::MapGroupsAndRoles.new(current_account.system_user_from_cache, agent_role).update_agent
      end

      def fetch_or_create_workspace_priv
        workspace_priv = @user.workspace_privileges.find_by(workspace_id: Workspace.current.display_id)
        if workspace_priv.nil?
          workspace_priv = @user.workspace_privileges.new({ user_id: @user.id, workspace_id: Workspace.current.display_id })
          return nil unless workspace_priv.save
        end
        workspace_priv
      end

      def agent_role
        {
          agent_id: @agent.id,
          workspace_id: Workspace.current.display_id,
          roles: [
            {
              role_id: role_id,
              scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'],
              group_id: nil,
              workspace_id: Workspace.current.display_id
            }
          ]
        }
      end
    end
  end
end
