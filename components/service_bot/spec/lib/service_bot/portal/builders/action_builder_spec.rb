# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Portal::Builders::ActionBuilder, type: :unit do
  subject(:builder) { described_class.new(params: params, template_params: template_params) }

  let(:params) { { conversation_id: 'abc-123', channel_type: 'support_portal' } }
  let(:agent_deployed) { false }

  let(:raise_action_instance) { instance_double(ServiceBot::Portal::Builders::RaiseTicketAction) }
  let(:search_action_instance) { instance_double(ServiceBot::Portal::Builders::SearchAction) }

  def stub_agent_deployed_on_portal(deployed:)
    allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(deployed)
    allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
      .with(Account.current.id, 'support_portal')
      .and_return(deployed)
  end

  before do
    @agent.make_current
    stub_agent_deployed_on_portal(deployed: agent_deployed)
    allow(ServiceBot::Portal::Builders::RaiseTicketAction).to receive(:new)
      .with(params: params)
      .and_return(raise_action_instance)

    allow(ServiceBot::Portal::Builders::SearchAction).to receive(:new)
      .with(params: params)
      .and_return(search_action_instance)

    allow(raise_action_instance).to receive(:build).and_return({ id: 'raise' })
    allow(search_action_instance).to receive(:build).and_return({ id: 'search' })
  end

  context 'when raise_a_ticket template param is present' do
    let(:template_params) { { raise_a_ticket: true } }

    it 'returns both raise and search actions' do
      result = builder.build

      expect(result).to eq([
        { id: 'search' },
        { id: 'raise' }
      ])

      expect(ServiceBot::Portal::Builders::RaiseTicketAction).to have_received(:new).once
      expect(ServiceBot::Portal::Builders::SearchAction).to have_received(:new).once
    end

    context 'when agent is deployed on portal and preview is false' do
      let(:agent_deployed) { true }
      let(:params) { { conversation_id: 'abc-123', channel_type: 'support_portal', preview: false } }

      it 'returns both raise and search actions' do
        result = builder.build

        expect(result).to eq([
          { id: 'search' },
          { id: 'raise' }
        ])
        expect(ServiceBot::Portal::Builders::SearchAction).to have_received(:new).once
      end
    end

    context 'when agent is deployed on portal and preview is true' do
      let(:agent_deployed) { true }
      let(:params) { { conversation_id: 'abc-123', channel_type: 'support_portal', preview: true } }

      it 'returns only raise action' do
        result = builder.build

        expect(result).to eq([{ id: 'raise' }])
        expect(ServiceBot::Portal::Builders::SearchAction).not_to have_received(:new)
      end
    end

    context 'when agent is deployed on portal and preview is missing' do
      let(:agent_deployed) { true }

      it 'returns both raise and search actions' do
        result = builder.build

        expect(result).to eq([
          { id: 'search' },
          { id: 'raise' }
        ])
        expect(ServiceBot::Portal::Builders::SearchAction).to have_received(:new).once
      end
    end

    it 'skips Freddy::ConvSummary when agent is deployed on portal' do
      stub_agent_deployed_on_portal(deployed: true)
      expect(ServiceBot::Freddy::ConvSummary).not_to receive(:new)
      builder.build
    end

    it 'calls Freddy::ConvSummary when agent is not deployed on portal' do
      conv_summary = instance_double(ServiceBot::Freddy::ConvSummary, call: true)
      expect(ServiceBot::Freddy::ConvSummary).to receive(:new).with(params: params).and_return(conv_summary)
      expect(conv_summary).to receive(:call)
      builder.build
    end
  end

  describe '#include_search_action?' do
    let(:template_params) { { raise_a_ticket: true } }

    it 'returns true when agent is not deployed (line 40 early return)' do
      stub_agent_deployed_on_portal(deployed: false)
      expect(builder.send(:include_search_action?)).to be true
    end

    it 'returns false when agent is deployed and preview is true' do
      stub_agent_deployed_on_portal(deployed: true)
      deployed_builder = described_class.new(
        params: params.merge(preview: true),
        template_params: template_params
      )
      expect(deployed_builder.send(:include_search_action?)).to be false
    end
  end

  context 'when raise_a_ticket template param is NOT present' do
    let(:template_params) { {} }

    it 'returns an empty array' do
      expect(builder.build).to eq([])
    end
  end
end
