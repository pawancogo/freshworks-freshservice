# frozen_string_literal: true
module Middleware
  module Sidekiq
    module Server
      # AccountTracingMiddleware adds account ID to the trace after the main tracer middleware
      class AccountTracingMiddleware
        def call(_worker, msg, _queue)
          begin
            OpenTelemetry::Trace.current_span.set_attribute('account.id', msg['account_id']) if msg['account_id'].present? && OpenTelemetry::Trace.current_span.context.valid?
          rescue
            Rails.logger.info("Failed to attach account id to the span for sidekiq")
          end
          yield
        end
      end
    end
  end
end
