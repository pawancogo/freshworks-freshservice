# frozen_string_literal: true

require 'rts/sender'

module ServiceBot
  module Rts
    class PushToRts
      DEFAULT_CONTEXT_TYPE = 'portal-va'.freeze
      MAX_RETRIES = 3
      INITIAL_DELAY = 0.5 # 500ms

      def initialize(params:)
        @params = params
      end

      def call
        (MAX_RETRIES + 1).times do |attempt|
          response = send_to_rts
          return response if success?(response)
          break unless should_retry?(response, attempt)
          delay_and_log(attempt)
        end
      end

      private

      def send_to_rts
        ::Rts::Sender.new(context: context, message: message).call
      end

      def context
        {
          channel_name: @params[:channel_name],
          ti: @params[:ti],
          context_type: context_type
        }
      end

      def context_type
        @params[:context_type] || DEFAULT_CONTEXT_TYPE
      end

      def message
        @params[:message]
      end

      def success?(response)
        response&.status&.to_i == 200
      end

      def should_retry?(response, attempt)
        return false if response.nil? || attempt >= MAX_RETRIES
        response.status.to_i.between?(500, 599)
      end

      def delay_and_log(attempt)
        delay = INITIAL_DELAY * (2**attempt)
        Rails.logger.warn("[RTS] 5xx error, retrying in #{delay}s (attempt #{attempt + 1})")
        sleep(delay)
      end
    end
  end
end
