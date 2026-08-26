# frozen_string_literal: true

module Middleware
  module Karafka
    # Middleware class responsible for logging within the Karafka gem framework.
    class Logging
      def initialize(message)
        @message = message
      end

      # Middleware method to log messages using Rails logger, tagging each log entry with the UUID
      # obtained from `Karafka::Current.uuid`. It executes the block and then logs structured data
      # using `StructuredLogger.log`.
      def call(&block)
        Rails.logger.tagged(Current::Karafka.uuid) do
          block.call
          ::Karafka::StructuredLogger.log
        end
      end

      private

      attr_reader :message
    end
  end
end
