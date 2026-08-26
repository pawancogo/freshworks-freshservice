# frozen_string_literal: true
module Freddy
  module GenerativeAi
    class TicketResolutionNotesHandler < BaseHandler
      include Redis::OthersRedis

      attr_reader :ticket_id

      def initialize(params:)
        super(params: params)
        @ticket_id = @context[:ticket_id]
      end

      def post_process
        ticket_resolution_notes_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:ticket_resolution_notes] % { account_id: Account.current.id, ticket_display_id: ticket_id }
        if generated_text.blank? || errors.present?
          remove_others_redis_key(ticket_resolution_notes_key)
        else
          BaseRedis.add_to_hash(ticket_resolution_notes_key, @context[:lang], generated_response_body.to_json)
          BaseRedis.set_expiry(ticket_resolution_notes_key, Ticket::FreddyTicketConstants::RESPONSE_SUGGESTER_KEY_EXPIRY)
        end
      end

      private

      def skip_rts?
        @context[:internal]
      end

      def generated_response_body
        { generated_text: generated_text,
          prompt_io_trace_id: prompt_io_trace_id
        }
      end
    end
  end
end
