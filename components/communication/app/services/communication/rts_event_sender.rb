# frozen_string_literal: true

module Communication
  module RtsEventSender
    include ZoomConstants

    def send_event_to_rts(channel_name, trace_id, message, context_type)
      Rails.logger.info({message: '--- Sending message to RTS ---', channel_name: channel_name, trace_id: trace_id}.to_json)

      rts_response = Rts::Sender.new(
        context: {"channel_name": channel_name, "ti": trace_id, "context_type": context_type},
        message: message
      ).call

      if rts_response.success?
        Rails.logger.info({message: '--- RTS Message Sent Successfully ---', channel_name: channel_name, trace_id: trace_id}.to_json)
      else
        Rails.logger.error({message: '--- RTS Message Sending Failed ---', channel_name: channel_name, trace_id: trace_id}.to_json)
      end
    end
  end
end
