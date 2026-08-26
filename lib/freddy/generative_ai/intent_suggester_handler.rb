# frozen_string_literal: true
module Freddy
  module GenerativeAi
    class IntentSuggesterHandler < BaseHandler
      include Redis::OthersRedis

      def post_process
        response_suggester_key = Ticket::FreddyTicketConstants::REDIS_KEYS[@context[:context_type].to_sym] % { account_id: Account.current.id, ticket_display_id: ticket_id, user_id: rts_user_id }
        if generated_text.blank? || errors.present?
          remove_others_redis_key(response_suggester_key)
        else
          BaseRedis.add_to_hash(response_suggester_key, @context[:lang], generated_response_body.to_json)
          BaseRedis.set_expiry(response_suggester_key, Ticket::FreddyTicketConstants::RESPONSE_SUGGESTER_KEY_EXPIRY)
        end
      end

      private

      def generated_response_body
        { generated_text: generated_text,
          prompt_io_trace_id: prompt_io_trace_id
        }
      end

      def ticket_id
        @context[:ticket_id]
      end
    end
  end
end
