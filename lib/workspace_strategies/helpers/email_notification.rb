# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module EmailNotification
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[scoper show_agent_notifications list_tab_items supported_modules ignorable_user_notifications email_notifications].freeze
      end

      def itsm_scoper(workspace)
        association = ::Workspace.single_workspace_mode ? 'sw_email_notifications' : 'email_notifications'
        workspace.safe_send(association)
      end

      def msp_scoper(workspace)
        workspace_id = workspace.ws_specific_email_notifications_enabled? ? workspace.display_id : ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        notifications = ::Account.current.email_notifications.where(workspace_id: workspace_id)
        workspace.global_workspace? ? notifications : notifications.overridable_ws_notifications
      end

      def itsm_show_agent_notifications
        true
      end

      def msp_show_agent_notifications
        ::Workspace.current.global_workspace?
      end

      def itsm_supported_modules
        @itsm_supported_modules ||= (Itil::EmailNotificationsController::HELPDESK_CONST + CommonConstants::ITIL_MODULES + Itil::EmailNotificationsController::OTHER_CONST).freeze
      end

      def msp_supported_modules
        @msp_supported_modules ||= (Itil::EmailNotificationsController::HELPDESK_CONST + [:user]).freeze
      end

      def msp_ignorable_user_notifications
        @msp_ignorable_user_notifications ||= Itil::EmailNotification::USERS_NOTIFICATIONS
      end

      # In single workspace mode, all user notifications will be listed under ticket module but in multi workspace
      # mode, except USER_INVITATION_FRESHID, all user notifications will be available globally in ticket module
      def itsm_ignorable_user_notifications
        ::Workspace.single_workspace_mode ? [] : itsm_user_notifications
      end

      def itsm_list_tab_items
        tab_items = ['Tickets']
        if ::User.current.business_agent?
          # [:ticket, :task, :fr_project]
          add_business_agent_items(tab_items)
        else
          # Multi Workspace mode
          # [:ticket, :problem, :change, :release, :cmdb, :contract, :task, :purchase_order, :oncall_scheduling, :status_page]
          if ::Workspace.multi_workspace_mode?
            add_multi_workspace_items(tab_items)
          else
            # Single workspace mode
            # [:ticket, :problem, :change, :release, :cmdb, :contract, :project, :task, :purchase_order, :fr_project, :oncall_scheduling, :status_page]
            add_default_items(tab_items, true)
            tab_items << 'fr_project' if ::Account.current.features_included?(:fr_project)
            tab_items << 'oncall_scheduling' if ::Account.current.features_included?(:oncall_scheduling)
            tab_items << 'status_page' if ::Account.current.features_included?(:status_page)
            tab_items << 'journeys' if ::Account.current.journeys_enabled?
          end
        end
        tab_items
      end

      def msp_list_tab_items
        tab_items = %w(Users Tickets)
        tab_items << 'Tasks' if ::Workspace.current.global_workspace?
        tab_items
      end

      def itsm_user_notifications
        @itsm_user_notifications ||= [ Itil::EmailNotification::USER_ACTIVATION, Itil::EmailNotification::AGENT_API_KEY_ENABLED, Itil::EmailNotification::AGENT_API_KEY_DISABLED ]
      end

      ##### Local methods to get the list of tabs for ITSM and MSP workspaces #####
      def add_business_agent_items(tab_items)
        tab_items << 'Tasks'
        tab_items << 'fr_project' if ::Workspace.current.global_workspace? && ::Account.current.features_included?(:fr_project)
      end

      def add_multi_workspace_items(tab_items)
        if ::Workspace.current.global_workspace?
          tab_items << 'Projects' if ::Account.current.features_included?(:project)
          tab_items << 'fr_project' if ::Account.current.features_included?(:fr_project)
          tab_items << 'journeys' if ::Account.current.journeys_enabled?
        else
          add_default_items(tab_items)
          tab_items << 'oncall_scheduling' if ::Workspace.current.features_included?(:oncall_scheduling)
          tab_items << 'status_page' if ::Workspace.current.features_included?(:status_page)
        end
      end

      def add_default_items(tab_items, include_projects = false)
        tab_items.concat(%w(Problems Changes Releases)) if ::Workspace.current.itil_enabled?
        tab_items << 'CMDB' if ::Account.current.features_included?(:cmdb)
        tab_items << 'Contracts' if ::Account.current.features_included?(:contract)
        tab_items << 'Projects' if include_projects && ::Account.current.features_included?(:project)
        tab_items << 'Tasks'
        tab_items << 'Purchase_Order' if ::Account.current.features_included?(:purchase_order)
      end

      def itsm_email_notifications(_workspace, email_notifications)
        email_notifications
      end

      def msp_email_notifications(workspace, _email_notifications)
        workspace.ws_specific_email_notifications_enabled? ? workspace.sw_email_notifications.exclude_overridable_global_notifications : workspace.sw_email_notifications
      end
    end
  end
end
