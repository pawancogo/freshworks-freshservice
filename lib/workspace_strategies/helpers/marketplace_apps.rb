# frozen_string_literal: true
module WorkspaceStrategies
  module Helpers
    module MarketplaceApps
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[set_calendar_event_date calendar_sync_integration_enabled? allowed_workspaces].freeze
      end

      def msp_set_calendar_event_date(object, installed_app)
        build_event_time_range(object.due_by)
      end

      def itsm_set_calendar_event_date(object, installed_app)
        return if !Account.current.workload_management_enabled? && (object.is_a?(Itil::Problem) || object.is_a?(Helpdesk::Ticket))

        start_time, end_time = extract_event_times(object, installed_app)
        build_event_time_range(start_time, end_time)
      end

      def msp_calendar_sync_integration_enabled?(object, installed_app)
        object.is_a?(Helpdesk::Ticket) ? installed_app.configs_allow_tickets : object.calendar_sync_integration_enabled?(installed_app)
      end

      def itsm_calendar_sync_integration_enabled?(object, installed_app)
        object.calendar_sync_integration_enabled?(installed_app)
      end

      def msp_allowed_workspaces(user)
        if Account.current.msp_client_acl?
          user.user_roles.exists?(workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) ? user.account.workspaces.visible : itsm_allowed_workspaces(user)
        else
          user.account.workspaces.visible
        end
      end

      def itsm_allowed_workspaces(user)
        user.workspace_privileges.includes(:workspace).exclude_archived_workspace.reject { |ws_priv| ws_priv.workspace_id == ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }.map(&:workspace)
      end

      def extract_event_times(object, installed_app)
        if object.is_a?(Itil::ItTask)
          return [object.planned_start_date, object.planned_end_date].compact if Account.current.workload_management_enabled? && installed_app.configs_use_wlm_dates
          return [object.due_by]
        end

        [object.planned_start_date, object.planned_end_date].compact
      end

      def build_event_time_range(start_time, end_time = nil)
        [start_time, (end_time || (start_time.present? ? start_time + 30.minutes : nil))]
      end
    end
  end
end
