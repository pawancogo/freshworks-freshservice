# frozen_string_literal: true

require 'rts/sender'
require_relative '../../../../lib/ticket/post_incident_report/constants'

module Ticket
  module PostIncidentReport
    module RtsEventSender
      include Ticket::PostIncidentReport::Constants

      def send_pir_event_to_rts(action_type)
        # Log and return if no user context available (shouldn't happen in normal flow)
        if User.current.blank? && Account.current.system_user_from_cache.blank?
          Rails.logger.info "--- PIR RTS not sent as no user context available for account #{Account.current.id} and PIR #{display_id} ---"
          return
        end

        ticket_id = ticket.display_id
        trace_id = build_trace_id(ticket_id)

        rts_response = Rts::Sender.new(
          context: build_rts_context(ticket_id, trace_id),
          message: build_pir_rts_message(action_type)
        ).call

        log_rts_response(rts_response, trace_id)
      end

      private

      def build_trace_id(ticket_id)
        "#{PIR_RTS_EVENT_CONTEXT_TYPE}_#{ticket_id}_#{SecureRandom.hex(4)}"
      end

      def build_rts_context(ticket_id, trace_id)
        {
          "channel_name": "#{PIR_RTS_CHANNEL_NAME}#{ticket_id}",
          "ti": trace_id,
          "context_type": PIR_RTS_EVENT_CONTEXT_TYPE
        }
      end

      def build_pir_rts_message(action_type)
        metadata = {
          actor_id: get_actor_id
        }

        {
          event: PIR_RTS_EVENT_ACTIONS[action_type.to_sym],
          module_type: 'post_incident_report',
          module_id: display_id,
          source_type: 'ticket',
          source_id: ticket.display_id,
          metadata: metadata,
          timestamp: Time.current.utc.iso8601
        }
      end

      def get_actor_id
        # Use current user if available, otherwise fall back to system user
        User.current&.id || Account.current.system_user_from_cache&.id
      end

      def log_rts_response(response, trace_id)
        if response.success?
          Rails.logger.info({
            message: '--- PIR RTS Message Sent Successfully ---',
            pir_id: display_id,
            trace_id: trace_id
          }.to_json)
        else
          Rails.logger.error({
            message: '--- PIR RTS Message Sending Failed ---',
            pir_id: display_id,
            trace_id: trace_id
          }.to_json)
        end
      end
    end
  end
end
