# frozen_string_literal: true
module Sidekiq
  class JobLogWriter
    class << self
      def log_details(msg: , params: , options: {}, logger: FsLogger, log_event_class: Sidekiq::JobLogEvent)
        log_event = log_event_class.new(msg: msg, params: params, options: options)
        logger.sidekiq_bb(log_event.to_log_line)
      end
    end
  end
end
