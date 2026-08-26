# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module AgentGroup
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[portal_url default_workspace_id workspace_id_for_groups multi_ws_group_mapping? workspace_id_inclusion agent_group_link_url].freeze
      end

      def msp_default_workspace_id
        ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      end

      def itsm_default_workspace_id
        ::Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      end

      def msp_portal_url
        Client.msp_client_portal.host
      end

      def itsm_portal_url
        Account.current.full_domain
      end

      def msp_workspace_id_inclusion(workspace_id)
        [::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, workspace_id]
      end

      def itsm_workspace_id_inclusion(workspace_id)
        workspace_id
      end

      def itsm_workspace_id_for_groups(workspace_id)
        workspace_id.to_i
      end

      def msp_workspace_id_for_groups(_workspace_id)
        ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      end

      def itsm_multi_ws_group_mapping?
        false
      end

      def msp_multi_ws_group_mapping?
        Account.current.msp_client_acl?
      end

      # ITSM: Generate agent group URL using legacy group path when workspace_id is nil
      # @param group_id [Integer] the agent group ID
      # @param group_name [String] the agent group name
      # @param workspace_id [Integer, nil] the workspace ID
      # @param agent_groups_path [Proc] rails path helper for agent groups
      # @param group_path [Proc] rails path helper for legacy group path
      # @return [String] the agent group link HTML
      def itsm_agent_group_link_url(group_id:, group_name:, workspace_id: nil, agent_groups_path:, group_path:)
        if workspace_id.present?
          resolved_workspace_id = itsm_workspace_id_for_groups(workspace_id)
          agent_group_url = "/ws/#{resolved_workspace_id}#{agent_groups_path.call}/#{group_id}"
          "<a target='_blank' href='#{agent_group_url}'>#{group_name}</a>"
        else
          "<a target='_blank' href='#{group_path.call(group_id)}'>#{group_name}</a>"
        end
      end

      # MSP: Generate agent group URL always using global workspace (display_id: 1)
      # @param group_id [Integer] the agent group ID
      # @param group_name [String] the agent group name
      # @param workspace_id [Integer, nil] the workspace ID (unused, always uses global workspace)
      # @param agent_groups_path [Proc] rails path helper for agent groups
      # @param group_path [Proc] rails path helper (unused in MSP)
      # @return [String] the agent group link HTML
      def msp_agent_group_link_url(group_id:, group_name:, workspace_id: nil, agent_groups_path:, group_path:)
        resolved_workspace_id = msp_workspace_id_for_groups(workspace_id)
        agent_group_url = "/ws/#{resolved_workspace_id}#{agent_groups_path.call}/#{group_id}"
        "<a target='_blank' href='#{agent_group_url}'>#{group_name}</a>"
      end
    end
  end
end
