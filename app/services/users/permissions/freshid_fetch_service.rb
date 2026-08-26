# frozen_string_literal: true
module Users
  module Permissions
    class FreshidFetchService < ApplicationService
      attr_reader :user, :fetch_type

      def initialize(user:, fetch_type:)
        @user = user
        @fetch_type = fetch_type
      end

      def call
        response = fetch_permissions_from_freshid_with_version
        return { data: {}, version: nil } if response.nil?

        scoped_permissions = response.dig(:user_permissions, :scoped_permissions)
        # FreshID returns version in account_data_version field
        authz_version = response[:account_data_version]

        return { data: {}, version: authz_version } if scoped_permissions.nil?

        permissions_data = case fetch_type
        when :user_privileged_groups
          build_user_privileged_groups_hash(scoped_permissions)
        when :user_privileged_workspaces
          build_user_privileged_workspaces_hash(scoped_permissions)
        else
          {}
        end

        { data: permissions_data, version: authz_version }
      rescue => e
        Rails.logger.error("Failed to fetch user permissions from FID - user_id: #{user.id}, fetch_type: #{fetch_type}, error_message: #{e.message}")
        { data: {}, version: nil }
      end

      private

      def fetch_scoped_permissions
        response = fetch_permissions_from_freshid({user_id: user.id.to_s})
        response && response.dig(:user_permissions, :scoped_permissions)
      end

      def fetch_permissions_from_freshid_with_version
        fetch_permissions_from_freshid({user_id: user.id.to_s})
      end

      def fetch_permissions_from_freshid(params)
        Freshid::V2::Models::RbacReadPermissions.list_all_permissions_of_fs_user(
          params,
          user.account.organisation_domain,
          'freshservice',
          user.account.id.to_s
        )
      end

      def build_user_privileged_groups_hash(scoped_permissions)
        build_permissions_hash(scoped_permissions, :group)
      end

      def build_user_privileged_workspaces_hash(scoped_permissions)
        # Build hash of permissions grouped by privilege with workspace IDs eg: { manage_tickets: [w1, w2, w3], view_problems: [w1, w2] }
        result_hash = build_permissions_hash(scoped_permissions, :workspace)
        result_hash[:helpdesk_actions] = user.workspace_privileges.pluck(:workspace_id) if user.agent?
        result_hash
      end

      def build_permissions_hash(scoped_permissions, type)
        scoped_permissions.each_with_object({}) do |workspace_permission, result_hash|
          workspace = find_workspace_from_permission(workspace_permission)
          next unless workspace
          if type == :group
            extract_permissions_for_groups(workspace_permission, workspace, result_hash)
          else
            extract_permissions_for_workspace(workspace_permission, workspace, result_hash)
          end
        end
      end

      def find_workspace_from_permission(workspace_permission)
        user.account.workspaces_from_cache_by_display_ids[workspace_permission[:workspace_id].to_i]
      end

      def extract_permissions_for_workspace(workspace_permission, workspace, result_hash)
        workspace_id = workspace.display_id
        is_business_workspace = workspace.business_workspace?
        each_scope_permission(workspace_permission) do |_scope_data, permission_key|
          next if is_business_workspace && Helpdesk::Roles::UNACCESSIBLE_BUSINESS_WORKSPACE_PRIVILEGES.include?(permission_key)
          result_hash[permission_key] ||= []
          allowed_workspace_ids = fetch_allowed_workspaces(workspace_id)
          result_hash[permission_key].concat(allowed_workspace_ids) unless result_hash[permission_key].include?(workspace_id)
        end
      end

      def extract_permissions_for_groups(workspace_permission, workspace, result_hash)
        workspace_id = workspace.display_id
        each_scope_permission(workspace_permission) do |scope_data, permission_key|
          next unless scope_data[:scope] == :SPECIFIED_GROUP
          group_ids = scope_data[:groups].map(&:to_i)
          result_hash[permission_key] ||= {}
          allowed_workspace_ids = fetch_allowed_workspaces(workspace_id)
          allowed_workspace_ids.each do |ws_id|
            result_hash[permission_key][ws_id] ||= []
            result_hash[permission_key][ws_id] |= group_ids
          end
        end
      end

      def each_scope_permission(workspace_permission)
        scope_info = workspace_permission[:scope_info] || []
        scope_info.each do |scope_data|
          permissions = scope_data[:permissions] || []
          permissions.each do |permission|
            yield(scope_data, permission.to_sym)
          end
        end
      end

      def fetch_allowed_workspaces(workspace_id)
        WorkspaceStrategies::Helpers::UserRole.fetch('allowed_workspaces', workspace_id: workspace_id)
      end
    end
  end
end
