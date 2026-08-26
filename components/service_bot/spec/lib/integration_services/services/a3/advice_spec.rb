# frozen_string_literal: true

require 'spec_helper'

RSpec.describe IntegrationServices::Services::A3::Advice, type: :unit do
  let(:account) { instance_double('Account', id: 1, full_domain: 'demo.freshservice.com') }
  let(:user) { instance_double('User', id: 99, email: 'agent@example.com') }
  let(:payload) { '{"product_trigger_type":"ticket_handover_to_ai_agent"}' }
  let(:ai_agent_studio_config) do
    {
      host: '/a3-service',
      advice_path: '/ai-apps/api/v1/advice'
    }.with_indifferent_access
  end

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(User).to receive(:current).and_return(user)
    allow(Thread.current).to receive(:[]).with(:message_uuid).and_return('msg-uuid-123')
    stub_const('SERVICE_BOT_CONFIG', { ai_agent_studio: ai_agent_studio_config })
    allow_any_instance_of(described_class).to receive(:generate_jwt_token).and_return('stubbed.jwt.token')
  end

  describe '#call' do
    it 'makes http PUT request via A3Proxy and returns response' do
      proxy_instance = instance_double('VirtualAgent::A3Proxy')
      response = double('response', body: '{}', status: 200)

      expect(VirtualAgent::A3Proxy).to receive(:new).with(
        request_method: :put,
        url: '/a3-service/ai-apps/api/v1/advice',
        headers: hash_including(
          'Authorization' => /^Bearer /,
          'Content-Type' => 'application/json',
          'x-request-id' => 'msg-uuid-123',
          'account-id' => '1'
        ),
        body: payload,
        handler_type: :a3
      ).and_return(proxy_instance)

      expect(proxy_instance).to receive(:call).and_return(response)
      expect(Rails.logger).to receive(:info).with(/A3::Advice request/)

      result = described_class.new(payload: payload).call
      expect(result).to eq(response)
    end

    it 'includes JWT token in Authorization header' do
      proxy_instance = instance_double('VirtualAgent::A3Proxy')
      allow(proxy_instance).to receive(:call).and_return(double(body: '{}', status: 200))
      allow(VirtualAgent::A3Proxy).to receive(:new).and_return(proxy_instance)

      described_class.new(payload: payload).call

      expect(VirtualAgent::A3Proxy).to have_received(:new).with(
        hash_including(
          headers: hash_including(
            'Authorization' => /^Bearer [A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+$/
          )
        )
      )
    end
  end

  describe '#url (private)' do
    it 'concatenates host and advice_path from config' do
      service = described_class.new(payload: payload)
      expect(service.send(:url)).to eq('/a3-service/ai-apps/api/v1/advice')
    end
  end

  describe '#configs (private)' do
    it 'returns ai_agent_studio config from SERVICE_BOT_CONFIG' do
      service = described_class.new(payload: payload)
      expect(service.send(:configs)).to eq(ai_agent_studio_config)
    end
  end
end
