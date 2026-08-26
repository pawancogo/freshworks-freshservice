# frozen_string_literal: true

module Ticket
  class UnwatchMultipleWorker < BaseWorker

    sidekiq_options queue: :ticket_bulk_actions

    def perform(args)
      set_current_user(args)
      Helpdesk::Subscription.tkt_watchers.where(ticket_id: args[:ticket_ids], user_id: args[:user_id]).destroy_all
    end
  end
end
