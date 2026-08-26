# frozen_string_literal: true
module Ticket
  class class ResolutionSummaryWorker < TicketSummaryWorker
    sidekiq_options queue: :ticket_summary, retry: 0
  end
end
