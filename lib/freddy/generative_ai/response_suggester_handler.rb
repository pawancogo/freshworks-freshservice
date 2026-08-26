# frozen_string_literal: true
module Freddy
  module GenerativeAi
    class ResponseSuggesterHandler < BaseHandler
      include Redis::OthersRedis

      attr_reader :ticket_id

      def initialize(params:)
        super(params: params)
        @ticket_id = @context[:ticket_id]
        @articles_used = params[:articles_used]
      end

      def post_process
        response_suggester_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:response_suggester] % { account_id: Account.current.id, ticket_display_id: ticket_id, user_id: rts_user_id }
        response_suggester_user_ids = Ticket::FreddyTicketConstants::REDIS_KEYS[:response_suggester_user_ids] % { account_id: Account.current.id, ticket_display_id: ticket_id}
        if generated_text.blank? || errors.present?
          remove_others_redis_key(response_suggester_key)
        else
          BaseRedis.add_to_hash(response_suggester_key, @context[:lang], generated_response_body.to_json)
          BaseRedis.sadd(response_suggester_user_ids, @context[:user_id])
          BaseRedis.set_expiry(response_suggester_key, Ticket::FreddyTicketConstants::RESPONSE_SUGGESTER_KEY_EXPIRY)
        end
      end

      def generated_response_body
        { generated_text: generated_text,
          message_id: message_id,
          articles_used: @articles_used,
          prompt_io_trace_id: prompt_io_trace_id
        }
      end

      def rts_req_body
        generated_response_body.merge!(errors: errors)
      end

    end
  end
end
