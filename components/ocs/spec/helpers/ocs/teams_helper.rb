# frozen_string_literal: true

require_relative 'channel_helper'

module Ocs
  module TeamsHelper
    include ChannelHelper

    def ticket_created_params_teams
      ticket_created_params.merge({
        channel_type: 'ms_teams',
        template: 'ticket_created_notification_msteams'
      })
    end

    def ticket_updated_params_teams(action_id:, oncall_ticket:)
      ticket_updated_params(action_id: action_id, oncall_ticket: oncall_ticket).merge(
        {
          template: 'ticket_created_notification_msteams',
          channel_type: 'ms_teams'
        })
    end

    def ticket_created_keys_teams
      ticket_created_keys << :shift_name
    end

    def ticket_updated_keys_teams
      ticket_updated_keys.concat([:private_note_text, :already_escalated_user_name, :error, :ocs_agent_actions, :action_response_code, :shift_name])
    end

    def ticket_updated_keys_teams_notify_params
      ticket_updated_keys_teams.concat([:callback_meta])
    end

    def notify_created_ticket_params_teams
      {
        payload: { ticket_display_id: @oncall_ticket.display_id, user_email: @agent.make_current.email, ocs_user_type: 'agent', shift_name: 'UK On Call Shift', channel_type: 'ms_teams', template: 'ticket_created_notification_msteams'},
        callback_meta: @callback_meta
      }
    end
  end
end
