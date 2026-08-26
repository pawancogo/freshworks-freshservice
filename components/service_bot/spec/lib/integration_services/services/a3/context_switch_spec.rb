# frozen_string_literal: true

require 'spec_helper'

RSpec.describe IntegrationServices::Services::A3::ContextSwitch, type: :unit do
  let(:organisation) { instance_double('Organisation', id: 501) }
  let(:account) do
    instance_double(
      'Account',
      id: 42,
      full_domain: 'example.freshservice.com',
      organisation: organisation
    )
  end
  let(:freshid_authorization) { instance_double('FreshidAuthorization', uid: 'fid-uid-1') }
  let(:current_user) do
    instance_double(
      'User',
      id: 9,
      email: 'agent@example.com',
      name: 'Test Agent',
      freshid_authorization: freshid_authorization,
      system_user?: false,
      agent?: true,
      is_account_admin?: false,
      play_god_admin?: false
    )
  end
  let(:payload) do
    {
      parent_tenant_ticket_id: 't1',
      context_switch_tenant_ticket_id: 't2',
      channel_product: 'SLACK',
      user_id: 9
    }
  end
  let(:ai_agent_studio_config) do
    { host: 'https://a3.example.com' }.with_indifferent_access
  end

  before do
    allow(Account).to receive(:current).and_return(account)
    stub_const('SERVICE_BOT_CONFIG', { ai_agent_studio: ai_agent_studio_config })
    allow_any_instance_of(described_class).to receive(:generate_jwt_token).and_return('stubbed.jwt.token')
  end

  describe '#jwt_payload' do
    it 'delegates to AgentStudioJwtConcern with Account.current and a supplied current user' do
      instance = described_class.new(payload: payload)
      instance.instance_variable_set(:@current_user, current_user)

      payload_hash = instance.send(:jwt_payload)

      expect(payload_hash[:iss]).to eq(Ams::AgentStudioJwtConcern::PRODUCT)
      expect(payload_hash[:account_id]).to eq('42')
      expect(payload_hash[:account_domain]).to eq('example.freshservice.com')
      expect(payload_hash[:org_id]).to eq('501')
      expect(payload_hash[:user_id]).to eq('9')
      expect(payload_hash[:user_email]).to eq('agent@example.com')
      expect(payload_hash[:username]).to eq('Test Agent')
      expect(payload_hash[:org_user_id]).to eq('fid-uid-1')
      expect(payload_hash[:type]).to eq('agent')
      expect(payload_hash[:role]).to eq('agent')
    end
  end

  describe '#call' do
    it 'makes http PATCH request via A3Proxy and returns response' do
      proxy_instance = instance_double('VirtualAgent::A3Proxy')
      response = double('response', body: '{}', status: 200)

      expect(VirtualAgent::A3Proxy).to receive(:new).with(
        request_method: :patch,
        url: 'https://a3.example.com/ai-apps/api/v1/tickets/context-switch',
        headers: hash_including(
          'Authorization' => /^Bearer /,
          'Content-Type' => 'application/json'
        ),
        body: payload,
        handler_type: :a3
      ).and_return(proxy_instance)

      expect(proxy_instance).to receive(:call).and_return(response)

      result = described_class.new(payload: payload).call
      expect(result).to eq(response)
    end

    it 'logs and returns nil when A3Proxy raises' do
      proxy_instance = instance_double('VirtualAgent::A3Proxy')
      allow(VirtualAgent::A3Proxy).to receive(:new).and_return(proxy_instance)
      allow(proxy_instance).to receive(:call).and_raise(StandardError, 'connection reset')

      expect(Rails.logger).to receive(:error).with(
        'A3::ContextSwitch failed: account_id=42 url=https://a3.example.com/ai-apps/api/v1/tickets/context-switch error=StandardError: connection reset'
      )

      result = described_class.new(payload: payload).call
      expect(result).to be_nil
    end
  end
end
