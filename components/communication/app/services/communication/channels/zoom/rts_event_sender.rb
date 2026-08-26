# frozen_string_literal: true

module Communication
  module Channels
    module Zoom
      class RtsEventSender
        include Communication::RtsEventSender
        include ZoomConstants

        def initialize(communication_id, meeting_id, logger_context = {})
          @communication_id = communication_id
          @meeting_id = meeting_id
          @logger_context = logger_context
        end

        def send_artifact_available_event
          communication = Communication::CommunicationMessage.find(communication_id)
          ticket_id = communication.object_id
          trace_id = generate_trace_id(ticket_id)

          message = build_rts_message(ticket_id)
          send_event_to_rts("#{COMM_RTS_CHANNEL_NAME}#{ticket_id}", trace_id, message, ZOOM_RTS_EVENT_CONTEXT_TYPE)

          log_info('Successfully sent RTS event', trace_id: trace_id)
        rescue => e
          log_error('Error sending RTS event', error: e.message, backtrace: e.backtrace.first(3).join(' | '))
          # Don't fail the job for this non-critical operation
        end

        private

        attr_reader :communication_id, :meeting_id, :logger_context

        def generate_trace_id(ticket_id)
          "#{ZOOM_RTS_EVENT_TRACE_ID_PREFIX}#{ticket_id}_#{communication_id}_#{SecureRandom.hex(RANDOM_HEX_STRING_LENGTH)}"
        end

        def build_rts_message(ticket_id)
          metadata = {
            status: 'ended',
            actor_id: nil
          }

          {
            event: 'artifact_available',
            channel_type: 'zoom',
            module_type: 'ticket',
            module_id: ticket_id.to_s,
            resource_type: 'meeting',
            resource_id: meeting_id.to_s,
            metadata: metadata
          }
        end

        def log_info(message, trace_id: nil)
          context_string = build_context_string(trace_id: trace_id)
          Rails.logger.info("[RtsEventSender] #{message}#{context_string}")
        end

        def log_error(message, error: nil, backtrace: nil)
          context_string = build_context_string
          full_message = [message, error].compact.join(', error: ')
          full_message += ", backtrace: #{backtrace}" if backtrace
          Rails.logger.error("[RtsEventSender] #{full_message}#{context_string}")
        end

        def build_context_string(trace_id: nil)
          parts = []
          parts << "account_id: #{Account.current&.id}" if Account.current&.id
          parts << "ticket_id: #{logger_context[:ticket_id]}" if logger_context[:ticket_id]
          parts << "communication_id: #{communication_id}" if communication_id
          parts << "trace_id: #{trace_id}" if trace_id

          parts.any? ? " - #{parts.join(', ')}" : ''
        end
      end
    end
  end
end
