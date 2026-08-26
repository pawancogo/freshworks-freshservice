# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module Announcement
      include AnnouncementConstants

      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[create_fields update_fields private_api_fields valid_includes default_workspace_id department_sideload allowed_workspaces validatable_workspace_id].freeze
      end

      def msp_create_fields
        MSP_CREATE_FIELDS
      end

      def itsm_create_fields
        CREATE_FIELDS
      end

      def msp_update_fields
        MSP_UPDATE_FIELDS
      end

      def itsm_update_fields
        UPDATE_FIELDS
      end

      def msp_private_api_fields
        MSP_PRIVATE_API_FIELDS
      end

      def itsm_private_api_fields
        PRIVATE_API_FIELDS
      end

      def msp_valid_includes
        MSP_VALID_INCLUDES
      end

      def itsm_valid_includes
        VALID_INCLUDES
      end

      def msp_default_workspace_id
        ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      end

      def itsm_default_workspace_id
        ::Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      end

      def msp_department_sideload
        nil
      end

      def itsm_department_sideload
        SideLoadOption.new(:departments, Itil::DepartmentBlueprint, :support, :departments)
      end

      def msp_allowed_workspaces
        Account.current.global_workspace_from_cache
      end

      def itsm_allowed_workspaces
        Account.current.workspaces.visible
      end

      def itsm_validatable_workspace_id(workspace_id)
        workspace_id
      end

      def msp_validatable_workspace_id(_workspace_id)
        ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      end
    end
  end
end
