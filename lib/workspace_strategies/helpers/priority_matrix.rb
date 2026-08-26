# frozen_string_literal: true
module WorkspaceStrategies
  module Helpers
    module PriorityMatrix
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[seed_workspace_id seed_enabled_status accessible_workspace? priority_matrix].freeze
      end

      def itsm_seed_workspace_id
        ::Workspace.primary_workspace_display_id
      end

      def msp_seed_workspace_id
        ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      end

      def itsm_seed_enabled_status
        true
      end

      def msp_seed_enabled_status
        ::Workspace.current.global_workspace?
      end

      def itsm_accessible_workspace?
        ::Workspace.current.nil? || ::Workspace.current.global_workspace?
      end

      def msp_accessible_workspace?
        ::Workspace.current.nil?
      end

      def itsm_priority_matrix(workspace)
        enabled_priority_matrix(workspace)
      end

      def msp_priority_matrix(workspace)
        enabled_priority_matrix(workspace) || enabled_priority_matrix(::Account.current.global_workspace_from_cache)
      end

      def enabled_priority_matrix(workspace)
        priority_matrix = workspace.priority_matrix_values_from_cache
        priority_matrix if priority_matrix&.enabled
      end
    end
  end
end
