# frozen_string_literal: true

module Middleware
  module Sidekiq
    module Client
      class PayloadSize
        def call(worker, msg, queue, redis_pool)
          payload_size = nil
          OpenTelemetry.tracer_provider.tracer.in_span("sidekiq_payload_size_calculation") do
            payload_size = msg['args'].first.to_s.bytesize
          end
          msg['sz'] = payload_size # For Enqueue logs and to avoid calculating again in server
          yield
        end
      end
    end
  end
end
