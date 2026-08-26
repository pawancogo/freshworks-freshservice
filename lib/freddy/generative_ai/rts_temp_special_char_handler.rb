# frozen_string_literal: true
module Freddy
  module GenerativeAi
    class RtsTempSpecialCharHandler
      def initialize(params:)
        @params = params
        @message_id = SecureRandom.hex(4)
      end

      def call
        store_message
        Rts::Sender.new(context: @params[:context], message: {message_id: @message_id}).call
      end

      def store_message
        BaseRedis.set_key_and_expiry("RTS_MESSAGE_#{@message_id}", message.to_json, 10.minutes.to_i)
      end

      def message
        @params.slice(:generated_text, :error, :prompt_io_trace_id)
      end
    end
  end
end
