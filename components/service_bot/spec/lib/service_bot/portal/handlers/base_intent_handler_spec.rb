# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Portal::Handlers::BaseIntentHandler, type: :unit do
  let(:params) do
    {
      responses: [{
        message_id: 'resp-123',
        search_keywords: 'vpn',
        conversation_id: 'conv-42'
      }],
      message_id: 'msg-789',
      fallback_search_required: true
    }
  end

  let(:template_params) { { title: 'Hello' } }

  subject { described_class.new(params, template_params) }

  describe '#initialize' do
    it 'assigns instance variables' do
      instance = described_class.new(params, template_params, mime_type: 'text/html')
      expect(instance.instance_variable_get(:@params)).to eq(params)
      expect(instance.instance_variable_get(:@template_params)).to eq(template_params)
      expect(instance.instance_variable_get(:@mime_type_override)).to eq('text/html')
    end
  end

  describe '#response' do
    it 'returns the first response' do
      expect(subject.response).to eq(params[:responses].first)
    end
  end

  describe '#build_payload' do
    context 'with default content' do
      it 'builds a payload hash without actions in content' do
        expect(subject.build_payload).to eq(
          mime_type: 'text/md',
          message_id: 'resp-123',
          content: { summary_text: nil, type: 'message', items: [] }.to_json,
          metadata: {
            trace_id: 'msg-789',
            conversation_id: 'conv-42',
            sources: [],
            search_keywords: 'vpn',
            fallback_search: true,
            feedback: { enabled: false }
          }
          )
      end
    end

    context 'with feedback' do
      let(:template_params) { { feedback: :feedback_and_raise_ticket, message: 'Feedback message' } }
      let(:raise_ticket_action) { { id: 'raise_ticket', type: 'link', url: 'http://example.com/ticket' } }

      before do
        allow(ServiceBot::Portal::Builders::RaiseTicketAction).to receive(:new).and_return(double(build: raise_ticket_action))
        allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(double(call: nil))
      end

      it 'includes only raise_ticket_action in metadata actions' do
        payload = subject.build_payload
        expect(payload[:content]).to eq({ summary_text: 'Feedback message', type: 'message', items: [] }.to_json)
        expect(payload[:metadata][:actions].size).to eq(1)
        expect(payload[:metadata][:actions]).to include(raise_ticket_action)
      end
    end

    context 'with raise_a_ticket' do
      let(:template_params) { { raise_a_ticket: true, message: 'Raise ticket message' } }
      let(:raise_ticket_action) { { id: 'raise_ticket', type: 'link', url: 'http://example.com/ticket' } }
      let(:search_action) { { id: 'search', type: 'search', url: 'http://example.com/search' } }

      before do
        allow(ServiceBot::Portal::Builders::RaiseTicketAction).to receive(:new).and_return(double(build: raise_ticket_action))
        allow(ServiceBot::Portal::Builders::SearchAction).to receive(:new).and_return(double(build: search_action))
        allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(double(call: nil))
        allow(ServiceBot::Portal::Builders::ActionBuilder).to receive(:new).and_return(double(build: [raise_ticket_action, search_action]))
      end
    end
  end

  describe '#mime_type' do
    it 'returns the default mime_type when override is not set' do
      expect(subject.mime_type).to eq('text/md')
    end

    it 'returns overridden mime_type if set' do
      instance = described_class.new(params, template_params, mime_type: 'text/html')
      expect(instance.mime_type).to eq('text/html')
    end
  end

  describe '#content' do
    it 'returns a content hash without actions' do
      content = subject.send(:content)
      expect(content).to be_a(Hash)
      expect(content.keys).to include(:summary_text, :type, :items)
      expect(content.keys).not_to include(:actions)
      expect(content[:summary_text]).to be_nil
      expect(content[:type]).to eq('message')
      expect(content[:items]).to eq([])
    end
  end

  describe '#metadata' do
    context 'default case' do
      it 'returns metadata hash without actions' do
        expect(subject.send(:metadata)).to eq(
          trace_id: 'msg-789',
          fallback_search: true,
          search_keywords: 'vpn',
          conversation_id: 'conv-42',
          feedback: { enabled: false },
          sources: []
          )
      end
    end

    context 'with feedback' do
      let(:template_params) { { feedback: :feedback_and_raise_ticket, message: 'Feedback message' } }
      let(:raise_ticket_action) { { id: 'raise_ticket', type: 'link', url: 'http://example.com/ticket' } }

      before do
        allow(ServiceBot::Portal::Builders::RaiseTicketAction).to receive(:new).and_return(double(build: raise_ticket_action))
        allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(double(call: nil))
      end

      it 'includes only raise_ticket_action in actions' do
        metadata = subject.send(:metadata)
        expect(metadata[:actions].size).to eq(1)
        expect(metadata[:actions]).to include(raise_ticket_action)
      end
    end

    context 'with raise_a_ticket' do
      let(:template_params) { { raise_a_ticket: true, message: 'Raise ticket message' } }
      let(:raise_ticket_action) { { id: 'raise_ticket', type: 'link', url: 'http://example.com/ticket' } }
      let(:search_action) { { id: 'search', type: 'search', url: 'http://example.com/search' } }

      before do
        allow(ServiceBot::Portal::Builders::RaiseTicketAction).to receive(:new).and_return(double(build: raise_ticket_action))
        allow(ServiceBot::Portal::Builders::SearchAction).to receive(:new).and_return(double(build: search_action))
        allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(double(call: nil))
        allow(ServiceBot::Portal::Builders::ActionBuilder).to receive(:new).and_return(double(build: [raise_ticket_action, search_action]))
      end
    end
  end

  describe '#extract_sources' do
    it 'returns an empty array by default' do
      expect(subject.send(:extract_sources)).to eq([])
    end
  end

  describe '#summary_text' do
    it 'returns the :message value from template_params' do
      handler = described_class.new(params, { message: 'Test summary' })
      expect(handler.send(:summary_text)).to eq('Test summary')
    end

    it 'returns nil if :message is not present' do
      expect(subject.send(:summary_text)).to be_nil
    end
  end

  describe '#action_array' do
    context 'with raise_a_ticket' do
      let(:template_params) { { raise_a_ticket: true, message: 'Raise ticket message' } }
      let(:raise_ticket_action) { { id: 'raise_ticket', type: 'link', url: 'http://example.com/ticket' } }
      let(:search_action) { { id: 'search', type: 'search', url: 'http://example.com/search' } }

      before do
        allow(ServiceBot::Portal::Builders::RaiseTicketAction).to receive(:new).and_return(double(build: raise_ticket_action))
        allow(ServiceBot::Portal::Builders::SearchAction).to receive(:new).and_return(double(build: search_action))
        allow(ServiceBot::Portal::Builders::ActionBuilder).to receive(:new).and_return(double(build: [raise_ticket_action, search_action]))
      end

      it 'returns actions from ActionBuilder' do
        expect(subject.send(:action_array)).to match_array([raise_ticket_action, search_action])
      end
    end

    context 'without raise_a_ticket' do
      it 'returns an empty array' do
        expect(subject.send(:action_array)).to be_empty
      end
    end
  end

  describe '#build_metadata' do
    it 'builds metadata with base fields' do
      expect(subject.send(:build_metadata)).to include(
        trace_id: 'msg-789',
        conversation_id: 'conv-42',
        sources: [],
        search_keywords: 'vpn',
        fallback_search: true,
        feedback: { enabled: false }
        )
    end
  end

  describe '#add_actions_to_metadata' do
    let(:base_metadata) { { trace_id: 'msg-789', conversation_id: 'conv-42' } }

    it 'adds actions to metadata when present' do
      allow(subject).to receive(:build_metadata_actions).and_return([{ id: 'action1', type: 'link' }])
      subject.send(:add_actions_to_metadata, base_metadata)
      expect(base_metadata[:actions]).to eq([{ id: 'action1', type: 'link' }])
    end

    it 'does not add actions if none present' do
      allow(subject).to receive(:build_metadata_actions).and_return([])
      subject.send(:add_actions_to_metadata, base_metadata)
      expect(base_metadata).not_to have_key(:actions)
    end
  end

  describe '#determine_actions' do
    let(:metadata_actions) { [{ id: 'action1', type: 'link' }] }

    context 'with feedback' do
      let(:base_metadata) { { feedback: { enabled: true }, trace_id: 'msg-789' } }

      it 'returns metadata_actions' do
        expect(subject.send(:determine_actions, metadata_actions, base_metadata)).to eq(metadata_actions)
      end
    end
  end

  describe '#build_raise_ticket_action' do
    let(:template_params) { { feedback: :feedback_and_raise_ticket } }
    let(:raise_ticket_action) { { id: 'raise_ticket', type: 'link', url: 'http://example.com/ticket' } }
    let(:params) do
      super().merge(channel_type: 'support_portal', metadata: { conversation_id: 'conv-42' })
    end

    before do
      @agent.make_current
      allow(ServiceBot::Portal::Builders::RaiseTicketAction).to receive(:new)
        .with(params: params, action_type: 'link')
        .and_return(double(build: raise_ticket_action))
    end

    def stub_agent_deployed_on_portal(deployed:)
      allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(deployed)
      allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
        .with(Account.current.id, 'support_portal')
        .and_return(deployed)
    end

    context 'when agent is not deployed on portal' do
      before { stub_agent_deployed_on_portal(deployed: false) }

      it 'calls Freddy::ConvSummary before building the raise-ticket action' do
        conv_summary = instance_double(ServiceBot::Freddy::ConvSummary, call: true)
        expect(ServiceBot::Freddy::ConvSummary).to receive(:new).with(
          params: params.merge(conversation_id: 'conv-42')
        ).and_return(conv_summary)
        expect(conv_summary).to receive(:call)
        expect(subject.send(:build_raise_ticket_action)).to eq(raise_ticket_action)
      end
    end

    context 'when agent is deployed on portal' do
      before { stub_agent_deployed_on_portal(deployed: true) }

      it 'skips Freddy::ConvSummary' do
        expect(ServiceBot::Freddy::ConvSummary).not_to receive(:new)
        expect(subject.send(:build_raise_ticket_action)).to eq(raise_ticket_action)
      end
    end
  end

  describe '#merge_additional_actions' do
    it 'returns metadata_actions if action_array is empty' do
      metadata_actions = [{ id: 'action1', type: 'link' }]
      allow(subject).to receive(:action_array).and_return([])
      expect(subject.send(:merge_additional_actions, metadata_actions)).to eq(metadata_actions)
    end
    it 'concats action_array when not empty' do
      metadata_actions = [{ id: 'action1', type: 'link' }]
      additional_actions = [{ id: 'raise_ticket', type: 'link' }]
      allow(subject).to receive(:action_array).and_return(additional_actions)

      result = subject.send(:merge_additional_actions, metadata_actions)

      expect(result).to eq([{ id: 'action1', type: 'link' }, { id: 'raise_ticket', type: 'link' }])
      expect(result).to equal(metadata_actions)
    end
  end
end
