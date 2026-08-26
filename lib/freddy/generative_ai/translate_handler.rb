# frozen_string_literal: true
module Freddy
  module GenerativeAi
    class TranslateHandler < BaseHandler
      MAX_PAYLOAD_SIZE = 16.kilobytes # To avoid pushing large payloads to RTS.
      def initialize(params:)
        @params = params
        @message_id = SecureRandom.hex(4)
      end

      def call
        push_full_payload_to_rts
        push_payload_hash_to_rts
      end

      private

      def push_payload_hash_to_rts
        store_message
        Rts::Sender.new(context: whitelisted_params[:context], message: params_with_messageid).call
      end

      def params_with_messageid
        new_hash = whitelisted_params.deep_dup
        new_hash[:messages].each { |message| message.delete(:translated_text) }
        new_hash[:message_id] = @message_id
        new_hash
      end

      def store_message
        BaseRedis.set_key_and_expiry("RTS_MESSAGE_#{@message_id}", whitelisted_params.to_json, 10.minutes.to_i)
      end

      def whitelisted_params
        @params[:freddy]
      end

      def push_full_payload_to_rts
        return if whitelisted_params.to_json.bytesize > MAX_PAYLOAD_SIZE
        Rts::Sender.new(context: whitelisted_params[:context], message: whitelisted_params).call
      end
    end
  end
end
