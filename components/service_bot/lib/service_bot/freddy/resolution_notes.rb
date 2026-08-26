# frozen_string_literal: true
module ServiceBot
  module Freddy
    class ResolutionNotes
      def initialize(ticket:)
        @ticket = ticket
        @account = Account.current
      end

      def call
        Rails.logger.info("Generating resolution notes for ticket #{@ticket.display_id}")
        SidekiqWorker.enqueue(Ticket::TicketSummaryWorker, resolution_notes_worker_args)
      rescue => e
        Rails.logger.error("Failed to generate resolution notes for ticket #{@ticket.display_id}: #{e.message}")
      end

      private

      def resolution_notes_worker_args
        {
          account_id: @account.id,
          ticket_id: @ticket.id,
          current_user_id: nil
        }.merge(resolution_notes_options)
      end
      
      def resolution_notes_worker_args
        {
          summary_type: :resolution,
          feature_name: :ticket_resolution_notes,
          target_lang: target_language,
          request_id: Thread.current[:message_uuid] || SecureRandom.uuid,
          regenerate: false,
          internal: true
        }
      end

      def target_language
        lang = @ticket.ticket_lang || @ticket.responder&.language || @account.language || I18n.default_locale
        Ticket::FreddyTicketConstants.target_language(lang.to_s)
      end
    end
  end
end
