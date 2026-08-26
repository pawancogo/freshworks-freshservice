# frozen_string_literal: true
module Middleware
  module Shoryuken
    module Server
      # AccountTracingMiddleware adds account ID to the trace after the main tracer middleware
      class AccountTracingMiddleware
        def call(worker_instance, queue, sqs_msg, body)
          begin
            account_id = JSON.parse(body)['account_id']
            OpenTelemetry::Trace.current_span.set_attribute('account.id', account_id) if account_id && OpenTelemetry::Trace.current_span.context.valid?
          rescue
            Rails.logger.info("Failed to attach account id to the span for shoryuken")
          end
          yield
        end
      end
    end
  end
end
