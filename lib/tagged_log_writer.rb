# frozen_string_literal: true
class TaggedLogWriter
  LOG_METHODS = %i(error info debug warn).freeze

  class << self
    LOG_METHODS.each do |method|
      define_method(method) do |msg:, tag: nil, logger: Rails.logger|
        tag ? log_with_tag(logger, method, msg, tag) : log_without_tag(logger, method, msg)
      end
    end

    private

    def log_with_tag(logger, method, msg, tag)
      logger.tagged(tag) { logger.send(method, msg) }
    end

    def log_without_tag(logger, method, msg)
      logger.send(method, msg)
    end
  end
end
