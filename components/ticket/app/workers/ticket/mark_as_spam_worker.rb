# frozen_string_literal: true

module Ticket
  class MarkAsSpamWorker < BaseWorker

    sidekiq_options queue: :ticket_bulk_actions

    def perform(args)
      set_current_user(args)
      items = Account.current.tickets.where(display_id: args[:ticket_display_ids])
      spam = args[:spam]
      items.each do |item|
        mark_as_spam(item, spam)
      end
    end

    private

    def mark_as_spam(item, spam)
      return true if item.spam == spam
      item.spam = spam
      item.save
    end
  end
end
