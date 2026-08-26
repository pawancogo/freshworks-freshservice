# frozen_string_literal: true

module Ticket
  class ReplyTranslationWorker < BaseWorker
    sidekiq_options queue: :ticket_reply_translation, retry: 0

    def perform(args)
      TicketReplyTranslationHandler.new(args).call
    end
  end
end
