# frozen_string_literal: true
module Freddy
  module GenerativeAi
    class BaseHandler
      attr_reader :channel_name, :generated_text, :rts_response, :rts_user_id, :errors, :message_id, :prompt_io_trace_id
      def initialize(params:)
        @context = params[:context]
        @channel_name = @context[:channel_name]
        @rts_user_id = @context[:user_id]
        @generated_text = params[:generated_text]
        @message_id = params[:message_id]
        @errors = Hash(params[:error])
        @prompt_io_trace_id = params[:prompt_io_trace_id]
      end

      def call
        pre_process
        push_to_rts_channel unless skip_rts?
        post_process if skip_rts? || rts_response.success?
      end

      private

      def pre_process
      end

      def push_to_rts_channel
        @rts_response = Rts::Sender.new(context: @context, message: rts_req_body).call
      end

      def post_process
      end

      def skip_rts?
        false
      end

      def rts_req_body
        {
          generated_text: generated_text,
          prompt_io_trace_id: @prompt_io_trace_id,
          errors: errors
        }
      end
    end
  end
end
