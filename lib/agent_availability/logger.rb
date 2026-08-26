# frozen_string_literal: true
module AgentAvailability
  class Logger
    class << self
      def error(tag:, message:, exception:, logger: Rails.logger)
        logger.tagged(tag) do
          logger.error("#{message} - Message: #{exception.message} - Backtrace: #{exception.backtrace.join("\n")}")
        end
      end

      def info(tag:, message:, logger: Rails.logger)
        logger.tagged(tag) do
          logger.info(message)
        end
      end
    end
  end
end
