# frozen_string_literal: true

require 'spec_helper'

RSpec.describe IntegrationServices::Services::ServiceBot::EventHandlers::Portal::MessageReceived, type: :unit do
  def input(message: {}, context: {})
    {
      params: {
        message: [message],
        context: context,
        channel_type: 'support_portal'
      }
    }.with_indifferent_access
  end

  before do
    @account = double('Account').as_null_object

    allow(@account).to receive(:id).and_return(42)
    allow(@account).to receive(:mode).and_return('freddy')
    allow(@account).to receive(:full_domain).and_return('demo.freshservice.com')
    allow(@account).to receive(:freshid_account_id).and_return('acc-789')
    allow(@account).to receive_message_chain(:organisation, :org_uid).and_return('org-123')
    allow(@account).to receive_message_chain(:subscription_from_cache, :ubx_subscription_id).and_return('sub-456')
    allow(@account).to receive(:virtual_agent_portal_enabled?).and_return(true)
    allow(@account).to receive(:mee_va_pricing_erm?).and_return(true)
    allow(@account).to receive(:va_summarize_enabled?).and_return(true)
    allow(@account).to receive(:chat_ai_agent_studio_enabled?).and_return(false)

    allow(Account).to receive(:current).and_return(@account)
    allow(User).to receive(:current).and_return(double('User', id: 99))
    allow(BaseRedis).to receive(:key_exists?).and_return(true) # skip handle_session (session already exists)
  end

  context 'when incoming message type is not query' do
    it 'returns nil and does not call advice' do
      allow(@account).to receive(:virtual_agent_portal_enabled?).and_return(true)

      message_received = described_class.new(input(message: { type: 'info' }))
      expect(message_received.call).to be_nil
    end
  end

  def stub_agent_deployed_on_portal(deployed:)
    allow(@account).to receive(:chat_ai_agent_studio_enabled?).and_return(deployed)
    allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
      .with(@account.id, 'support_portal')
      .and_return(deployed)
  end

  let(:query_message) do
    {
      type: 'query',
      content: { markdown_text: 'Help with VPN' },
      channel_message_id: 'm1'
    }
  end

  context 'when agent is not deployed on support portal (Freddy path)' do
    before { stub_agent_deployed_on_portal(deployed: false) }

    it 'calls freddy portal advice and returns result' do
      allow(@account).to receive(:virtual_agent_portal_enabled?).and_return(true)

      advice_service = instance_double('IntegrationServices::Services::Freddy::Portal::Advice')
      expect(IntegrationServices::Services::Freddy::Portal::Advice)
        .to receive(:new)
        .and_return(advice_service)

      expect(advice_service).to receive(:call).and_return('freddy-called')
      expect(IntegrationServices::Services::A3::Advice).not_to receive(:new)

      message = {
        type: 'query',
        content: { markdown_text: 'VPN issue <FC_EMAIL:test@example.com>' },
        channel_message_id: 'm1'
      }

      message_received = described_class.new(input(message: message))
      expect(message_received.call).to eq('freddy-called')
    end

    it 'uses Freddy when agent studio is enabled but no account-level portal mapping exists' do
      allow(@account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
        .with(@account.id, 'support_portal')
        .and_return(false)

      advice_service = instance_double('IntegrationServices::Services::Freddy::Portal::Advice')
      expect(IntegrationServices::Services::Freddy::Portal::Advice).to receive(:new).and_return(advice_service)
      expect(advice_service).to receive(:call).and_return('freddy-called')
      expect(IntegrationServices::Services::A3::Advice).not_to receive(:new)

      expect(described_class.new(input(message: query_message)).call).to eq('freddy-called')
    end
  end

  context 'when agent is deployed on support portal (A3 path)' do
    before { stub_agent_deployed_on_portal(deployed: true) }

    it 'calls A3 portal advice and returns result' do
      a3_advice = instance_double('IntegrationServices::Services::A3::Advice')
      allow(IntegrationServices::Services::A3::Advice).to receive(:new).and_return(a3_advice)
      allow(a3_advice).to receive(:call).and_return('a3-called')

      payload_builder = instance_double('IntegrationServices::Services::A3::AdvicePayloadBuilder')
      expect(IntegrationServices::Services::A3::AdvicePayloadBuilder)
        .to receive(:new)
        .with(
          hash_including(
            params: hash_including(:message, :channel_type),
            channel_context: hash_including(
              event_type: :message_received,
              channel_type: 'support_portal',
              markdown_text: 'Help with VPN',
              dm_thread_id: 'm1',
              is_parent_message: true
            ),
            is_parent_message: true,
            query_text: 'Help with VPN',
            product_ticket_id: 'm1'
          )
        )
        .and_return(payload_builder)
      allow(payload_builder).to receive(:build).and_return('{"payload": "json"}')

      message_received = described_class.new(input(message: query_message))
      expect(message_received.call).to eq('a3-called')
    end

    it 'passes built payload to A3 Advice' do
      payload_builder = instance_double('IntegrationServices::Services::A3::AdvicePayloadBuilder')
      allow(IntegrationServices::Services::A3::AdvicePayloadBuilder)
        .to receive(:new)
        .and_return(payload_builder)
      allow(payload_builder).to receive(:build).and_return('{"custom":"payload"}')

      expect(IntegrationServices::Services::A3::Advice)
        .to receive(:new)
        .with(payload: '{"custom":"payload"}')
        .and_return(double(call: 'ok'))

      described_class.new(input(message: query_message)).call
    end
  end

  describe '#a3_portal_advice_enabled?' do
    let(:handler) { described_class.new(input(message: query_message)) }

    it 'is true when agent studio is enabled and an active support_portal mapping exists' do
      stub_agent_deployed_on_portal(deployed: true)
      expect(handler.send(:a3_portal_advice_enabled?)).to be true
    end

    it 'is false when agent studio is disabled' do
      allow(@account).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
      allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?).and_return(true)

      expect(handler.send(:a3_portal_advice_enabled?)).to be false
    end

    it 'is false when not deployed and preview is absent' do
      allow(@account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
        .with(@account.id, 'support_portal')
        .and_return(false)

      expect(handler.send(:a3_portal_advice_enabled?)).to be false
    end

    it 'is true when preview is present even when agent is not deployed' do
      stub_agent_deployed_on_portal(deployed: false)
      preview_input = input(message: query_message)
      preview_input[:params][:preview] = true

      expect(described_class.new(preview_input).send(:a3_portal_advice_enabled?)).to be true
    end

    it 'checks deployment for the channel_type param' do
      allow(@account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      expect(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
        .with(@account.id, 'support_portal')
        .and_return(true)

      handler.send(:a3_portal_advice_enabled?)
    end
  end

  describe 'preview mode' do
    let(:message) do
      { type: 'query', content: { markdown_text: 'hi' }, channel_message_id: 'm1' }
    end

    let(:preview_input) do
      {
        params: {
          message: [message],
          context: {},
          channel_type: 'support_portal',
          preview: true
        }
      }.with_indifferent_access
    end

    def stub_a3_advice
      payload_builder = instance_double('IntegrationServices::Services::A3::AdvicePayloadBuilder')
      allow(IntegrationServices::Services::A3::AdvicePayloadBuilder).to receive(:new).and_return(payload_builder)
      allow(payload_builder).to receive(:build).and_return('{"payload":"json"}')
      a3_advice = instance_double('IntegrationServices::Services::A3::Advice')
      allow(IntegrationServices::Services::A3::Advice).to receive(:new).and_return(a3_advice)
      allow(a3_advice).to receive(:call).and_return('a3-called')
    end

    it 'skips handle_session when params[:preview] is true' do
      stub_agent_deployed_on_portal(deployed: true)
      stub_a3_advice

      handler = described_class.new(preview_input)
      expect(handler).not_to receive(:handle_session)
      handler.call
    end

    it 'calls A3 advice when preview is true even when agent is not deployed' do
      stub_agent_deployed_on_portal(deployed: false)
      stub_a3_advice

      expect(IntegrationServices::Services::Freddy::Portal::Advice).not_to receive(:new)

      expect(described_class.new(preview_input).call).to eq('a3-called')
    end
  end

  describe '#portal_va_enabled?' do
    it 'returns false when virtual_agent_portal_enabled? is false even if chat_ai_agent_studio_enabled? is true' do
      allow(@account).to receive(:virtual_agent_portal_enabled?).and_return(false)
      allow(@account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)

      message_received = described_class.new(input(message: { type: 'query' }))
      expect(message_received.send(:portal_va_enabled?)).to be false
    end

    it 'returns false when both virtual_agent_portal_enabled? and chat_ai_agent_studio_enabled? are false' do
      allow(@account).to receive(:virtual_agent_portal_enabled?).and_return(false)
      allow(@account).to receive(:chat_ai_agent_studio_enabled?).and_return(false)

      message_received = described_class.new(input(message: { type: 'query' }))
      expect(message_received.send(:portal_va_enabled?)).to be false
    end
  end
end
