# frozen_string_literal: true

module Ticket
  class SharerAccessRevokeWorker < BaseWorker
    sidekiq_options queue: :ticket_bulk_actions

    def perform(args)
      ::Ticket::SharerAccessRevokeService.call(ticket_id: args[:ticket_id])
    end
  end
end
