# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Tracing::SpanAttributes, type: :unit do
  let(:span) { double('span') }

  before do
    allow(OpenTelemetry::Trace).to receive(:current_span).and_return(span)
    allow(span).to receive(:set_attribute)
  end

  describe '.record' do
    # Classification: Low Importance
    # Type: Happy Path
    # Scenario: Namespaced span attributes are recorded
    # Impact: Webhook utilization tracing metadata
    it 'sets namespaced attributes and skips nil values' do
      expect(span).to receive(:set_attribute).with('webhook.workflow_id', '12')
      expect(span).not_to receive(:set_attribute).with('webhook.entity_id', anything)

      described_class.record(:webhook, workflow_id: 12, entity_id: nil)
    end

    # Classification: Low Importance
    # Type: Edge Case
    # Scenario: OpenTelemetry failure during span recording
    # Impact: Webhook worker and callback requests continue when tracing fails
    it 'does not raise when OpenTelemetry fails' do
      allow(OpenTelemetry::Trace).to receive(:current_span).and_raise(StandardError.new('OTel error'))

      expect { described_class.record(:webhook, result: 'success') }.not_to raise_error
    end
  end

  describe '.record_webhook_result_span' do
    # Classification: Low Importance
    # Type: Happy Path
    # Scenario: Flint webrequest callback span attributes
    # Impact: Web request utilization tracing in Datadog
    it 'records flint webrequest span attributes' do
      described_class.record_webhook_result_span(
        workflow_id: 27_001_236_711,
        status_code: 200,
        entity_id: 1_425_520,
        result: 'success',
        version: 'FLINT_WEBHOOK'
      )

      expect(span).to have_received(:set_attribute).with('webhook.workflow_id', '27001236711')
      expect(span).to have_received(:set_attribute).with('webhook.status_code', '200')
      expect(span).to have_received(:set_attribute).with('webhook.entity_id', '1425520')
      expect(span).to have_received(:set_attribute).with('webhook.result', 'success')
      expect(span).to have_received(:set_attribute).with('webhook.version', 'FLINT_WEBHOOK')
    end

    # Classification: Low Importance
    # Type: Happy Path
    # Scenario: Trigger webhook worker span attributes with retry_count
    # Impact: Default webhook utilization tracing in Datadog
    it 'records default webhook worker span attributes including retry_count' do
      described_class.record_webhook_result_span(
        workflow_id: 12,
        status_code: 200,
        entity_id: 100,
        result: 'failure',
        version: 'FS_DEFAULT_WEBHOOK',
        retry_count: 0
      )

      expect(span).to have_received(:set_attribute).with('webhook.workflow_id', '12')
      expect(span).to have_received(:set_attribute).with('webhook.status_code', '200')
      expect(span).to have_received(:set_attribute).with('webhook.entity_id', '100')
      expect(span).to have_received(:set_attribute).with('webhook.result', 'failure')
      expect(span).to have_received(:set_attribute).with('webhook.retry_count', '0')
      expect(span).to have_received(:set_attribute).with('webhook.version', 'FS_DEFAULT_WEBHOOK')
    end

    # Classification: Low Importance
    # Type: Edge Case
    # Scenario: Nil span attribute values are omitted
    # Impact: Avoids invalid empty tracing fields
    it 'skips nil attributes' do
      described_class.record_webhook_result_span(
        workflow_id: nil,
        status_code: nil,
        entity_id: nil,
        result: 'failure',
        version: 'FLINT_WEBHOOK'
      )

      expect(span).to have_received(:set_attribute).with('webhook.result', 'failure')
      expect(span).to have_received(:set_attribute).with('webhook.version', 'FLINT_WEBHOOK')
      expect(span).not_to have_received(:set_attribute).with('webhook.workflow_id', anything)
      expect(span).not_to have_received(:set_attribute).with('webhook.status_code', anything)
      expect(span).not_to have_received(:set_attribute).with('webhook.entity_id', anything)
      expect(span).not_to have_received(:set_attribute).with('webhook.retry_count', anything)
    end

    # Classification: Low Importance
    # Type: Edge Case
    # Scenario: Non-string result values are stringified for spans
    # Impact: Consistent Datadog attribute types
    it 'stringifies non-string result values' do
      described_class.record_webhook_result_span(
        workflow_id: 1,
        status_code: 200,
        entity_id: 1,
        result: :success,
        version: 'FLINT_WEBHOOK'
      )

      expect(span).to have_received(:set_attribute).with('webhook.result', 'success')
    end
  end
end
