# frozen_string_literal: true
require_relative 'streaming_event_processor'

module ServiceBot
  class StreamingEventWorker < BaseWorker
    sidekiq_options queue: :freshchannel_config, retry: false

    def perform(args)
      processor = StreamingEventProcessor.new(
        params: args[:params],
        handler_class: args[:handler_class],
        sequence: args[:sequence],
        retries: args[:retries]
      )
      processor.process
    end
  end
end
