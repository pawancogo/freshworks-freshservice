# frozen_string_literal: true

module Tracing
  module SpanAttributes
    module_function

    def record(namespace, **attributes)
      span = OpenTelemetry::Trace.current_span
      prefix = namespace.to_s

      attributes.each do |name, value|
        next if value.nil?

        span.set_attribute("#{prefix}.#{name}", value.to_s)
      end
    rescue StandardError => e
      Rails.logger.error("Failed to record OpenTelemetry span attributes for #{namespace}: #{e.message}")
    end

    def record_webhook_result_span(workflow_id:, status_code:, entity_id:, result:, version:, retry_count: nil)
      record(
        :webhook,
        workflow_id: workflow_id,
        status_code: status_code,
        entity_id: entity_id,
        result: result.to_s,
        retry_count: retry_count,
        version: version
      )
    end
  end
end
