# frozen_string_literal: true

module ServiceBot
  module Channels
    module ConfirmationMessage
      def confirm_message(ticket_id)
        SidekiqWorker.enqueue(ServiceBot::ServiceBotNotificationsWorker, {
          config_name: 'ticket_confirmation',
          object_id: ticket_id,
          channel_type: :service_bot_slack,
          options: { doer_id: current_user.id }
        })
      end
    end
  end
end
