# frozen_string_literal: true

require_relative 'channel_helper'

module Ocs
  module SlackHelper
    include ChannelHelper

    def ticket_created_params_slack
      ticket_created_params.merge({
        channel_type: 'slack',
        template: 'ticket_created_notification'
      })
    end

    def ticket_updated_params_slack(action_id: , oncall_ticket:)
      ticket_updated_params(action_id: action_id, oncall_ticket: oncall_ticket).merge(
        {
          template: 'ticket_updated_notification',
          channel_type: 'slack',
          performer_response_url: 'https://hooks.slack.com/actions/T02UMHNA138/3029647194695/3Ev2uc4U00CUfK1FidyID8Gj'
        })
    end

    def notify_created_ticket_params_slack
      {
        payload: { ticket_display_id: @oncall_ticket.display_id, user_email: @agent.make_current.email, ocs_user_type: 'agent', channel_type: 'slack', template: 'ticket_created_notification'},
        callback_meta: @callback_meta
      }
    end
  end
end
