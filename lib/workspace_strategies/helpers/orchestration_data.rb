# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module OrchestrationData
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      ITSM_ONLY_CATEGORIES = %i[okta azure microsoftad azure_cloud aws aws_discovery].freeze
      ITSM_ONLY_WORKFLOWS = %i[okta azure gcalendar microsoftad azure_cloud aws aws_discovery].freeze

      def allowed_keys
        @allowed_keys ||= %i[service_items workflows seeding_target_workspace].freeze
      end

      def itsm_service_items(data_object)
        # Return all service items for ITSM mode
        data_object.base_service_items
      end

      def msp_service_items(data_object)
        # Filter out restricted service items for MSP mode
        filtered_items = data_object.base_service_items.dup
        # Remove restricted service categories for MSP
        ITSM_ONLY_CATEGORIES.each do |category|
          filtered_items.delete(category)
        end
        filtered_items
      end

      def itsm_workflows(data_object)
        # Return all workflows for ITSM mode
        data_object.base_workflows
      end

      def msp_workflows(data_object)
        # Filter out restricted workflows for MSP mode
        filtered_workflows = data_object.base_workflows.dup
        # Remove restricted workflow categories for MSP
        ITSM_ONLY_WORKFLOWS.each do |category|
          filtered_workflows.delete(category)
        end
        filtered_workflows
      end

      def itsm_seeding_target_workspace(current_workspace_id = nil)
        return current_workspace_id if current_workspace_id.present?

        ::Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      end

      def msp_seeding_target_workspace(_current_workspace_id = nil)
        ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      end
    end
  end
end
