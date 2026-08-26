# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module Activity
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[show_system_user_link? department_link_url].freeze
      end

      # ITSM: System user should be shown as a link
      # @return [Boolean]
      def itsm_show_system_user_link?
        true
      end

      # MSP: System user should NOT be shown as a link (no profile page exists)
      # @return [Boolean]
      def msp_show_system_user_link?
        false
      end

      # ITSM: Generate standard department URL
      # @param department_id [Integer] the department ID
      # @param department_name [String] the department name
      # @param workspace_id [Integer, nil] the workspace ID (not used in ITSM mode)
      # @param itil_department_path [Proc] rails path helper
      # @return [String] the department link HTML
      def itsm_department_link_url(department_id:, department_name:, workspace_id: nil, itil_department_path:)
        "<a target='_blank' href='#{itil_department_path.call(department_id)}'>#{department_name}</a>"
      end

      # MSP: Generate client-scoped department URL
      # @param department_id [Integer] the department ID
      # @param department_name [String] the department name
      # @param workspace_id [Integer] the workspace/client ID
      # @param itil_department_path [Proc] rails path helper (fallback)
      # @return [String] the department link HTML
      def msp_department_link_url(department_id:, department_name:, workspace_id: nil, itil_department_path:)
        if workspace_id.present?
          "<a target='_blank' href='/a/clients/#{workspace_id}?current_tab=departments&selected_item=#{department_id}'>#{department_name}</a>"
        else
          # Fallback to ITSM URL if workspace_id is not available
          "<a target='_blank' href='#{itil_department_path.call(department_id)}'>#{department_name}</a>"
        end
      end
    end
  end
end
