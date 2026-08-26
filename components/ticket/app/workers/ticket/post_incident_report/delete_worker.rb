# frozen_string_literal: true

module Ticket
  module PostIncidentReport
    # This worker class is responsible for deleting post-incident reports associated with tickets using Sidekiq.
    class DeleteWorker < BaseWorker
      sidekiq_options queue: :pir_delete, retry: 3

      # Perform the deletion of a post-incident report associated with a ticket.
      #
      # @param args [Hash] The arguments hash containing information about the ticket.
      # @option args [Integer] :ticket_id The ID of the ticket for which the post-incident report should be deleted.
      # @return [void]
      def perform(args)
        pir = Account.current.post_incident_reports.find_by(ticket_id: args[:ticket_id])
        return if pir.blank?

        # Destroy the post-incident report, if it exists.
        pir.destroy!
      end
    end
  end
end
