# frozen_string_literal: true
module Freddy
  module GenerativeAi
    class TicketSummaryHandler < BaseHandler
      include Redis::OthersRedis
      include Freddy::FreddyCopilotMetricsConcern

      attr_reader :ticket_id, :auto_resolution, :native_mobile

      def initialize(params:)
        super(params: params)
        @ticket_id = @context[:ticket_id]
        @auto_resolution = @context[:auto_resolution]
        @is_native_mobile = @context[:native_mobile]
      end

      def post_process
        return if !@is_native_mobile
        ticket_summary_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:ticket_summary] % { account_id: Account.current.id, ticket_display_id: ticket_id }
        if generated_text.blank? || errors.present?
          remove_others_redis_key(ticket_summary_key)
        else
          BaseRedis.add_to_hash(ticket_summary_key, @context[:lang], generated_response_body.to_json)
          BaseRedis.set_expiry(ticket_summary_key, Ticket::FreddyTicketConstants::RESPONSE_SUGGESTER_KEY_EXPIRY)
          save_summary if auto_resolution
        end
      end

      def pre_process
        return if @is_native_mobile
        save_summary unless generated_text.blank? || errors.present?
      end

      private

      def skip_rts?
        !!auto_resolution
      end

      def generated_response_body
        { generated_text: generated_text,
          prompt_io_trace_id: prompt_io_trace_id
        }
      end

      def save_summary
        @ticket = Account.current.tickets.find_by(display_id: ticket_id)
        @ticket.update_ticket_attributes({summary: generated_text.gsub("\n", '<br>'), initiated_by: @rts_user_id})
        extra_params = {
          summary: generated_text.gsub("\n", '<br>'),
          freddy_message_id: @message_id,
          initiated_by: @rts_user_id
        }
        event_type = Freddy::CopilotConstants::SUMMARY_ACTIONS[:TICKET_SUMMARY_AUTOSAVE_ON_FREDDY_CALLBACK]
        context_type = Freddy::CopilotConstants::CONTEXT_TYPES[:TICKET_SUMMARY]
        log_copilot_metrics(event_type: event_type, context_type: context_type, ticket_ids: @ticket.display_id, extra_params: extra_params)
        send_copilot_analytics(action: event_type, context_type: context_type)
      end

      def send_copilot_analytics(action:, context_type:)
        Freddy::CopilotReportsGenerate.new(params: {
          action: action,
          context_type: context_type,
          ticket_id: @ticket.display_id,
          user_id: @rts_user_id
        }).call
      end

      def rts_req_body
        return super if @is_native_mobile

        response = Ticket::TicketBlueprint.render_as_hash(@ticket, { view: :ticket_summary_view, root: :ticket })
        response[:errors] = errors
        response
      end
    end
  end
end
