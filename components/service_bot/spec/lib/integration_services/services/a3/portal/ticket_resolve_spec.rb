# frozen_string_literal: true

require 'spec_helper'
require 'cgi'

RSpec.describe IntegrationServices::Services::A3::Portal::TicketResolve, type: :unit do
  let(:account) { instance_double('Account', id: 123) }

  let(:a3_ticket_id) { 'thread-123' }
  let(:status) { 'RESOLVED' }
  let(:service) { described_class.new(a3_ticket_id: a3_ticket_id, status: status) }

  let(:mock_response) do
    double('Response', body: '{}', status: 200)
  end

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(User).to receive(:current).and_return(nil)
    allow_any_instance_of(described_class).to receive(:generate_jwt_token).and_return('mock-jwt-token')
    stub_const('SERVICE_BOT_CONFIG', {
      ai_agent_studio: {
        host: 'https://test-emailbot.freshpo.com'
      }
    })
  end

  describe '#initialize' do
    it 'captures constructor inputs and current context' do
      current_user = instance_double('User', id: 44)
      allow(User).to receive(:current).and_return(current_user)
      instance = described_class.new(a3_ticket_id: a3_ticket_id, status: status)

      expect(instance.instance_variable_get(:@a3_ticket_id)).to eq(a3_ticket_id)
      expect(instance.instance_variable_get(:@status)).to eq(status)
      expect(instance.instance_variable_get(:@account)).to eq(account)
      expect(instance.instance_variable_get(:@current_user)).to eq(current_user)
    end
  end

  describe '#call' do
    context 'with valid parameters' do
      let(:proxy_instance) { instance_double(VirtualAgent::A3Proxy) }

      before do
        allow(VirtualAgent::A3Proxy).to receive(:new).and_return(proxy_instance)
        allow(proxy_instance).to receive(:call).and_return(mock_response)
      end

      it 'makes PATCH request to A3 ticket status endpoint via A3Proxy' do
        expect(VirtualAgent::A3Proxy).to receive(:new).with(
          hash_including(
            request_method: :patch,
            url: "https://test-emailbot.freshpo.com/ai-apps/api/v1/tickets/status?tenant_ticket_id=#{CGI.escape(a3_ticket_id)}",
            headers: hash_including(
              'Content-Type' => 'application/json',
              'x-fwi-tenant-id' => Ams::AgentStudioJwtConcern::PRODUCT,
              'x-fwi-tenant-account-id' => account.id.to_s
            ),
            handler_type: :a3
          )
        ).and_return(proxy_instance)

        service.call
      end

      it 'sends correct payload with status only' do
        expect(VirtualAgent::A3Proxy).to receive(:new).with(
          hash_including(
            body: { status: 'RESOLVED' }.to_json
          )
        ).and_return(proxy_instance)

        service.call
      end

      it 'returns the response' do
        result = service.call
        expect(result).to eq(mock_response)
      end
    end

    context 'with HANDOFF status' do
      let(:status) { 'HANDOFF' }
      let(:proxy_instance) { instance_double(VirtualAgent::A3Proxy) }

      before do
        allow(VirtualAgent::A3Proxy).to receive(:new).and_return(proxy_instance)
        allow(proxy_instance).to receive(:call).and_return(mock_response)
      end

      it 'sends HANDOFF status in payload' do
        expect(VirtualAgent::A3Proxy).to receive(:new).with(
          hash_including(
            body: { status: 'HANDOFF' }.to_json
          )
        ).and_return(proxy_instance)

        service.call
      end
    end

    context 'when HTTP call fails' do
      it 'raises error for retry handling' do
        proxy_instance = instance_double(VirtualAgent::A3Proxy)
        allow(VirtualAgent::A3Proxy).to receive(:new).and_return(proxy_instance)
        allow(proxy_instance).to receive(:call).and_raise(StandardError.new('Connection refused'))
        expect(Rails.logger).to receive(:error).with(/A3::Portal::TicketResolve failed/)

        expect { service.call }.to raise_error(StandardError, 'Connection refused')
      end
    end
  end

  describe '#url' do
    it 'constructs the correct URL with URL-encoded tenant_ticket_id' do
      expect(service.send(:url)).to eq(
        "https://test-emailbot.freshpo.com/ai-apps/api/v1/tickets/status?tenant_ticket_id=#{CGI.escape(a3_ticket_id)}"
      )
    end

    context 'with special characters in ticket ID' do
      let(:a3_ticket_id) { 'thread 123&foo=bar' }

      it 'URL-encodes the ticket ID' do
        expect(service.send(:url)).to include("tenant_ticket_id=#{CGI.escape(a3_ticket_id)}")
      end
    end
  end

  describe '#headers' do
    it 'includes required headers matching FeedbackApi pattern' do
      allow(service).to receive(:generate_jwt_token).and_return('mock-jwt-token')
      headers = service.send(:headers)

      expect(headers['Authorization']).to eq('Bearer mock-jwt-token')
      expect(headers['Content-Type']).to eq('application/json')
      expect(headers['x-fwi-tenant-id']).to eq(Ams::AgentStudioJwtConcern::PRODUCT)
      expect(headers['x-fwi-tenant-account-id']).to eq(account.id.to_s)
    end
  end

  describe '#payload' do
    it 'includes only status (matches TicketStatusUpdateRequestDTO)' do
      payload = service.send(:payload)
      expect(payload).to eq({ status: 'RESOLVED' })
    end

    it 'does not include source (not needed by existing A3 endpoint)' do
      payload = service.send(:payload)
      expect(payload).not_to have_key(:source)
    end
  end
end
