# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3::FeedbackApi, type: :unit do
  let(:account) { Account.current }
  let(:payload) { { ticket_id: 'ticket-123', feedback_type: 'HELPFUL', channel_context: { trace_id: 'trace-456' } } }
  let(:jwt_token) { 'mock-jwt-token' }
  let(:proxy_response) { double('response', code: 200, body: '{"status":"ok"}') }
  let(:proxy_double) { instance_double(VirtualAgent::A3Proxy, call: proxy_response) }

  subject(:feedback_api) { described_class.new(payload: payload) }

  before do
    allow(feedback_api).to receive(:generate_jwt_token).and_return(jwt_token)
    allow(VirtualAgent::A3Proxy).to receive(:new).and_return(proxy_double)
  end

  describe '#call' do
    before do
      Thread.current[:message_uuid] = 'spec-message-uuid'
    end

    after do
      Thread.current[:message_uuid] = nil
    end

    it 'makes a POST request to the A3 feedback endpoint via A3Proxy' do
      feedback_api.call

      expect(VirtualAgent::A3Proxy).to have_received(:new).with(
        request_method: :post,
        url: "#{described_class::AI_AGENT_STUDIO_HOST}#{described_class::AI_AGENT_STUDIO_FEEDBACK_URI}",
        body: payload,
        headers: {
          'Authorization' => "Bearer #{jwt_token}",
          'Content-Type' => 'application/json',
          'x-fwi-tenant-account-id' => account.id.to_s,
          'x-fwi-tenant-id' => 'freshservice'
        },
        handler_type: :a3
      )
      expect(proxy_double).to have_received(:call)
    end

    context 'when the API call fails' do
      before do
        allow(proxy_double).to receive(:call).and_raise(StandardError.new('connection failed'))
      end

      it 'logs the error and re-raises' do
        expect(Rails.logger).to receive(:error).with(/A3 Feedback API failed/)
        expect { feedback_api.call }.to raise_error(StandardError)
      end
    end
  end
end
