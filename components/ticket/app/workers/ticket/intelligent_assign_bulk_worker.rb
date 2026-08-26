# frozen_string_literal: true

module Ticket
  class IntelligentAssignBulkWorker < BaseWorker
    sidekiq_options queue: :ticket_bulk_actions

    def perform(args)
      set_current_user(args)
      ticket_ids = args[:ticket_ids]
      return if ticket_ids.blank?

      ticket_ids.each do |ticket_id|
        process_single_ticket(ticket_id)
      end
    end

    private

    def process_single_ticket(ticket_id)
      ticket = Account.current.tickets.find_by(display_id: ticket_id)
      return unless ticket

      Ticket::SuggestAndAssignService.new(workspace: ticket.workspace, entity: ticket).call
    rescue => e
      handle_assignment_failure(ticket_id, e)
    end

    def handle_assignment_failure(ticket_id, exception)
      IntelligentAssignment::Logger.log_error(
        exception: exception,
        description: "Route-IQ bulk assignment failed for ticket #{ticket_id}",
        current_account_id: Account.current.id
      )
      enqueue_fallback_worker(ticket_id)
    end

    def enqueue_fallback_worker(ticket_id)
      SidekiqWorker.enqueue(Ticket::IntelligentAssignWorker, ticket_id: ticket_id)
    end
  end
end
