# frozen_string_literal: true

module ServiceBot
  module EventHandlers
    class MessageFailure
      ACTIONS = {
        TYPING: ServiceBot::MessageFailureHandler::Streaming,
      }.with_indifferent_access

      def initialize(input = {})
        @params = input[:params]
      end

      def call
        return unless valid_event?
        action_type.new(params: @params).call
      end

      private

      def valid_event?
        thread_id.present? && reference_id.present? && action_type.present?
      end

      def action_type
        ACTIONS[reference_id_type]
      end

      def thread_id
        @params.dig(:item, :ext_ch_msg_id)
      end

      def reference_id
        @reference_id ||= @params.dig(:item, :reference_id)&.split(":")
      end

      def reference_id_type
        reference_id[0]
      end
    end
  end
end
