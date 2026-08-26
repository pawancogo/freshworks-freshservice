# frozen_string_literal: true
module ServiceBot
  module WorkspaceHelper
    # Message Extensions event will be triggered for Msteams Raise Ticket from shortcut
    def set_current_workspace
      return unless esm_workspace_enabled_in_msteams? || @params[:channel_type].eql?('SLACK')
      if Workspace.multi_workspace_mode?
        ws_id = fetch_workspace_id
        @account.workspaces_from_cache_by_display_ids.fetch(ws_id, @account.workspaces_from_cache_by_display_ids[Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]).make_current
      elsif Workspace.single_workspace_mode
        @account.workspaces_from_cache_by_display_ids[Workspace.primary_workspace_display_id].make_current
      end
    end

    def workspace_label
      WorkspaceStrategies::Helpers::ServiceBot.fetch('workspace_label')
    end

    private

    def fetch_workspace_id
      workspace_id = workspace_id_from_state || @params.dig(:action_block, :payload, :value, :data, :workspace_id) || @params.dig(:teamsPayload, :workspace_id)
      workspace_id ||= WorkspaceStrategies::Helpers::ServiceBot.fetch('default_ticket_workspace_id', workspace_editable_in_portal?) unless workspace_id
      workspace_id.to_i
    end

    # state will be present only in case of slack
    def workspace_id_from_state
      state = @params.dig('action_block', 'payload', 'view', 'state', 'values')
      state['workspace_id'].values.first.dig('selectedOption', 'value') if state && state['workspace_id'].present?
    end

    def workspace_editable_in_portal?
      User.current.agent? || @account.ticket_fields_from_cache.detect { |field| field.field_type.eql?('default_workspace') && field.visible_in_portal? && field.editable_in_portal? }.present?
    end

    def esm_workspace_enabled_in_msteams?
      (@params[:channel_type].eql?('MS_TEAMS') || @params['event'].eql?('MESSAGE_EXTENSIONS')) &&
        ServiceBot::Msteams::CurrentTenant.new(
          tenant_id: @params.dig(:action_block, :payload, :channel, :channelUniqueId)
        ).msteams_v2_account?
    end
  end
end
