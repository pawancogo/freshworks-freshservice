# frozen_string_literal: true

module ServiceBot
  module Actions
    class StreamLoadingMessage
      def initialize(params:, sequence:, stream_id:)
        @params = params
        @sequence = sequence
        @stream_id = stream_id
      end

      def call
        I18n.locale = @params[:locale] if @params[:locale].present?
        ServiceBot::Actions::PostMessage.new(payload: streaming_payload).call
      end

      private

      def streaming_payload
        ServiceBot::Message::PayloadFactory.new(values: stream_values, type: :typing, to: ServiceBot.email_from_params(@params), params: @params).call
      end

      def stream_values
        {
          reference_id: "TYPING:#{@params.dig(:channel_context, :fs_request_id)}",
          text: "_#{I18n.t("answer_bot.templates.wait_a_moment_#{@sequence}")}_",
          stream_sequence: @sequence
        }.tap do |values|
          values[:stream_id] = @stream_id unless @sequence == 1
        end
      end
    end
  end
end
