# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Webhook do
  context '#perform' do

    before_all do
      @account.make_current
    end

    it 'Should enqueue Throttler job if response is 4xx' do
      Sidekiq::Worker.clear_all
      response = { text: { result: 'timeout' }, content_type: 'application/json' , status: 408 }
      allow(HttpRequestProxyForWf).to receive(:fetch_using_req_params).and_return(response)
      args = { params: { domain: 'https://domainwhichcausestimeout.com', encode_url: false, ssl_enabled: 'false', method: 'get', content_type: nil, timeout: 15, body: nil, wf_event_trigger_ids: '[1]' },
               retry_count: -1, auth_header: {}, rule_id: 1, node_id: 1, action_name: 'trigger_webhook',
               activity_data: { action_node_label: 'Trigger webhook ', act_on_id: 100, act_on_class: 'HelpdeskTicket' },
               current_user_id: nil, key: 'WEBHOOK_THROTTLER1' }
      described_class.new.perform(args)
      Sidekiq::Worker.jobs.size.should be_eql 1
      # clean-up
      Sidekiq::Worker.clear_all
    end

    it 'Should not enqueue Throttler job if response is 4xx and all retries are used' do
      Sidekiq::Worker.clear_all
      response = { text: { result: 'timeout' }, content_type: 'application/json' , status: 408 }
      allow(HttpRequestProxyForWf).to receive(:fetch_using_req_params).and_return(response)
      args = { params: { domain: 'https://domainwhichcausestimeout.com', encode_url: false, ssl_enabled: 'false', method: 'get', content_type: nil, timeout: 15, body: nil, wf_event_trigger_ids: '[1]' },
               retry_count: 5, auth_header: {}, rule_id: 1, node_id: 1, action_name: 'trigger_webhook',
               activity_data: { action_node_label: 'Trigger webhook ', act_on_id: 100, act_on_class: 'HelpdeskTicket' },
               current_user_id: nil, key: 'WEBHOOK_THROTTLER1' }
      described_class.new.perform(args)
      Sidekiq::Worker.jobs.size.should be_eql 0
      # clean-up
      Sidekiq::Worker.clear_all
    end

    describe 'webhook result span tracing' do
      let(:worker) { described_class.new }
      let(:activity_data) do
        { action_node_label: 'Trigger webhook', act_on_id: 100, act_on_class: 'Helpdesk::Ticket' }
      end
      let(:perform_args) do
        {
          params: { domain: 'https://example.com' },
          retry_count: 0,
          auth_header: {},
          rule_id: 12,
          node_id: 1,
          action_name: 'trigger_webhook',
          activity_data: activity_data
        }
      end
      let(:record_span_args) { { rule_id: 12, activity_data: { act_on_id: 100 } } }
      let(:record_span_response) { { status: 200 } }

      def stub_webhook_http_response(status, result: 'ok')
        response = { text: { result: result }, content_type: 'application/json', status: status }
        allow_any_instance_of(HttpRequestProxyForWf).to receive(:fetch_using_req_params).and_return(response)
      end

      describe '#perform' do
        # Classification: Low Importance
        # Type: Happy Path
        # Scenario: Successful webhook records span attributes
        # Impact: Trigger webhook utilization tracing
        it 'records webhook span attributes for 2xx response' do
          stub_webhook_http_response(200)
          expect(Tracing::SpanAttributes).to receive(:record_webhook_result_span).with(
            workflow_id: 12,
            status_code: 200,
            entity_id: 100,
            result: 'success',
            version: 'FS_DEFAULT_WEBHOOK',
            retry_count: nil
          )
          worker.perform(perform_args)
        end

        # Classification: Low Importance
        # Type: Edge Case
        # Scenario: OpenTelemetry failure during webhook perform
        # Impact: Webhook execution continues when tracing fails
        it 'does not fail when span attribute recording raises an error' do
          allow(Tracing::SpanAttributes).to receive(:record_webhook_result_span).and_raise(StandardError.new('OTel error'))
          stub_webhook_http_response(200)
          expect { worker.perform(perform_args) }.not_to raise_error
        end

        # Classification: Low Importance
        # Type: Happy Path
        # Scenario: Retry scheduled failure records retry_count on span
        # Impact: Retry attempt visibility in Datadog
        it 'records retry_count when retry is scheduled' do
          stub_webhook_http_response(408, result: 'timeout')
          args = perform_args.merge(retry_count: -1, key: 'WEBHOOK_THROTTLER1')
          expect(Tracing::SpanAttributes).to receive(:record_webhook_result_span).with(
            workflow_id: 12,
            status_code: 408,
            entity_id: 100,
            result: 'failure',
            version: 'FS_DEFAULT_WEBHOOK',
            retry_count: -1
          )
          worker.perform(args)
        end

        # Classification: Low Importance
        # Type: Edge Case
        # Scenario: Final failure omits retry_count when retry_interval is -1
        # Impact: Span attributes align with activity retry sentinel
        it 'omits retry_count when retries are exhausted' do
          stub_webhook_http_response(408, result: 'timeout')
          args = perform_args.merge(retry_count: 5, key: 'WEBHOOK_THROTTLER1')
          expect(Tracing::SpanAttributes).to receive(:record_webhook_result_span).with(
            workflow_id: 12,
            status_code: 408,
            entity_id: 100,
            result: 'failure',
            version: 'FS_DEFAULT_WEBHOOK',
            retry_count: nil
          )
          worker.perform(args)
        end
      end

      describe '#record_webhook_result_span' do
        # Classification: Low Importance
        # Type: Happy Path
        # Scenario: Worker delegates span fields to Tracing::SpanAttributes
        # Impact: Consistent webhook span attribute mapping
        it 'delegates worker fields to Tracing::SpanAttributes' do
          expect(Tracing::SpanAttributes).to receive(:record_webhook_result_span).with(
            workflow_id: 12,
            status_code: 200,
            entity_id: 100,
            result: 'success',
            version: 'FS_DEFAULT_WEBHOOK',
            retry_count: nil
          )

          worker.send(:record_webhook_result_span, record_span_args, record_span_response, 'success')
        end

        # Classification: Low Importance
        # Type: Edge Case
        # Scenario: String-keyed activity_data entity id is read
        # Impact: Correct entity_id on span when Sidekiq args use string keys
        it 'reads entity_id from string-keyed activity_data' do
          record_span_args[:activity_data] = { 'act_on_id' => 200 }

          expect(Tracing::SpanAttributes).to receive(:record_webhook_result_span).with(
            hash_including(entity_id: 200)
          )

          worker.send(:record_webhook_result_span, record_span_args, record_span_response, 'success')
        end

        # Classification: Low Importance
        # Type: Happy Path
        # Scenario: retry_count is forwarded to span attributes
        # Impact: Retry attempt visibility for trigger webhook
        it 'forwards retry_count to Tracing::SpanAttributes' do
          expect(Tracing::SpanAttributes).to receive(:record_webhook_result_span).with(
            workflow_id: 12,
            status_code: 408,
            entity_id: 100,
            result: 'failure',
            version: 'FS_DEFAULT_WEBHOOK',
            retry_count: -1
          )

          worker.send(:record_webhook_result_span, record_span_args, { status: 408 }, 'failure', -1)
        end
      end

      describe '#webhook_span_retry_count' do
        # Classification: Low Importance
        # Type: Happy Path
        # Scenario: retry_count recorded when retry is scheduled
        # Impact: Span retry_count matches activity attempt_no
        it 'returns attempt_no when a retry is scheduled' do
          expect(worker.send(:webhook_span_retry_count, 180, 0)).to eq(0)
        end

        # Classification: Low Importance
        # Type: Edge Case
        # Scenario: retry_count omitted when retry_interval is -1
        # Impact: Span omits retry_count for terminal success or failure
        it 'returns nil when retry_interval is -1' do
          expect(worker.send(:webhook_span_retry_count, -1, 0)).to be_nil
          expect(worker.send(:webhook_span_retry_count, -1, 5)).to be_nil
        end
      end
    end

    it 'Account Id should be printed as null if Account.current is nil' do
      Sidekiq::Worker.clear_all
      response = { text: { result: 'timeout' }, content_type: 'application/json' , status: 408 }
      allow(HttpRequestProxyForWf).to receive(:fetch_using_req_params).and_return(response)
      allow(Account).to receive(:current).and_return(nil)
      args = { params: { domain: 'https://domainwhichcausestimeout.com', encode_url: false, ssl_enabled: 'false', method: 'get', content_type: nil, timeout: 15, body: nil, wf_event_trigger_ids: '[1]' },
               retry_count: 5, auth_header: {}, rule_id: 1, node_id: 1, action_name: 'trigger_webhook',
               current_user_id: nil, key: 'WEBHOOK_THROTTLER1' }
      described_class.new.perform(args)
      Sidekiq::Worker.jobs.size.should be_eql 0
      # clean-up
      Sidekiq::Worker.clear_all
    end
  end
end
