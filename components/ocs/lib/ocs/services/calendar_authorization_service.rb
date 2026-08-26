# frozen_string_literal: true
module Ocs
  module Services
    class CalendarAuthorizationService < ApplicationService
      include Ocs::Privileges
      attr_reader :user, :schedule_id, :context

      def initialize(schedule_id: nil, context: 'calendar')
        @schedule_id = schedule_id
        @context = context
      end

      # The `CalendarAuthorizationController` is responsible for managing access to on-call calendar schedules based on user roles and privileges.
      # This API can retrieve the schedules a user is authorized to access:
      # 1. If `schedule_id` is provided, it checks if the user can access the specific schedule.
      # 2. Otherwise, it retrieves all schedules the user can access across all workspaces at the account level.
      #
      # Access Control Logic:
      # - Account Admin: Can access all schedules.
      # - Workspace Admin with the `view_schedules` privilege: Can access all schedules within their workspace.
      #   - Can access group schedules if they have either `view_schedules` (admin role) or `manage_tickets` (agent role) privilege within the group.

      # Returns accessible schedule IDs for the user.
      def call
        return fetch_schedule_ids_for_delegate_shifts if context == 'delegate_shifts'
        return fetch_all_schedules_for_admin if current_user.is_account_admin?

        # If a specific schedule ID is provided, check if the user has access to it for given schedule alone.
        schedule_id.present? ? fetch_single_schedule_access(schedule_id) : fetch_all_accessible_schedules
      end

      private

      # Returns all schedule IDs across user workspaces for the given privilege if the user has account-level access
      # Otherwise, returns only the schedule IDs accessible to the user under the specified privilege.
      def fetch_schedule_ids_for_delegate_shifts
        (accessible_schedules(current_user, current_account, :manage_tickets) |
          accessible_schedules(current_user, current_account, :view_schedules)) &
          (accessible_schedules(current_user, current_account, :override_shifts) |
            accessible_schedules(current_user, current_account, :delegate_oncall_shifts))
      end

      # Checks if the user can access a specific schedule.
      def fetch_single_schedule_access(schedule_id)
        group = current_account.groups_from_cache.detect { |group| group.ocs_schedule_id == schedule_id }
        return [] unless group

        access_to_group?(group) ? [schedule_id] : []
      end

      def fetch_all_schedules_for_admin
        current_account.groups_from_cache.map(&:ocs_schedule_id).compact
      end

      def fetch_all_accessible_schedules
        current_account.it_like_workspaces.flat_map do |workspace|
          fetch_workspace_schedules(workspace)
        end
      end

      def fetch_workspace_schedules(workspace)
        if workspace_admin?(workspace)
          all_ocs_groups_for_workspace(workspace).map(&:ocs_schedule_id)
        else
          accessible_schedules_for_workspace(workspace)
        end
      end

      def accessible_schedules_for_workspace(workspace)
        all_ocs_groups_for_workspace(workspace).select { |group| privileged_groups_in_account.include?(group.id) }.map(&:ocs_schedule_id)
      end

      def privileged_groups_in_account
        # for agents we want to include groups where they have manage_tickets privilege along with wether they are part of that group or not.
        current_user.accessible_groups(:view_schedules) | ( current_user.accessible_groups(:manage_tickets) & current_user.groups.map(&:id) )
      end

      def all_ocs_groups_for_workspace(workspace)
        workspace.groups_from_cache.select { |group| group.ocs_schedule_id.present? }
      end

      def access_to_group?(group)
        workspace_admin?(group.workspace) || privileged_groups_in_account.include?(group.id)
      end

      def workspace_admin?(workspace)
        workspaces_with_admin_access.include?(workspace)
      end

      def workspaces_with_admin_access
        @workspaces_with_admin_access ||= current_account.it_like_workspaces.select { |workspace| current_user.privilege?(:view_schedules, options: { workspace_id: workspace.display_id }) }
      end
    end
  end
end
