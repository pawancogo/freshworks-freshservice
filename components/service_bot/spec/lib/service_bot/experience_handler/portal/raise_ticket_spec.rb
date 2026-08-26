# frozen_string_literal: true
require 'rails_helper'

RSpec.describe ServiceBot::ExperienceHandler::Portal::RaiseTicket, type: :unit do
  subject(:handler) { described_class.new(params: params) }

  let(:params) do
    {
      action_id: 'raise_ticket',
      channel_type: 'support_portal',
      metadata: {
        request_id: 'req-123',
        conversation_id: 'conv-456',
        trace_id: 'trace-789'
      }
    }.with_indifferent_access
  end
  let(:account) { double('Account', id: 1) }
  let(:user) { double('User', id: 1) }
  let(:messages) { { 'conversation_summary' => 'VPN connection issues', 'subject' => 'VPN Failure' } }
  let(:conv_summary_instance) { instance_double(ServiceBot::Freddy::ConvSummary, call: true) }
  let(:feedback_instance) { instance_double(ServiceBot::Freddy::Feedback, call: true) }
  let(:success_response_instance) { instance_double(ServiceBot::ExperienceHandler::Portal::Response, call: expected_response) }
  let(:expected_response) do
    {
      response_code: '200',
      response_data: {
        success: true,
        actionId: 'raise_ticket',
        data: {
          redirect_url: 'support/tickets/new',
          payload: { description: 'VPN connection issues', subject: 'VPN Failure' }
        },
        metadata: {
          request_id: 'req-123',
          conversation_id: 'conv-456',
          trace_id: 'trace-789',
          version: 'v1'
        }
      }
    }
  end

  def stub_agent_deployed_on_portal(deployed:)
    allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(deployed)
    allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
      .with(account.id, 'support_portal')
      .and_return(deployed)
  end

  before do
    allow(ServiceBot::SUPPORT_PORTAL_ACTION_IDS_URLS).to receive(:[]).with(:raise_ticket).and_return('support/tickets/new')
    allow(ServiceBot::EVENT_SOURCE).to receive(:[]).with(:support_portal).and_return('support_portal')
    allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(conv_summary_instance)
    allow(ServiceBot::Freddy::Feedback).to receive(:new).and_return(feedback_instance)
    allow(handler).to receive(:messages).and_return(messages)
  end

  describe '#call' do
    before do
      allow(Account).to receive(:current).and_return(account)
      allow(User).to receive(:current).and_return(user)
      allow(handler).to receive(:wait_for_incident_form_fields).and_yield(true)
      allow(ServiceBot::ExperienceHandler::Portal::Response).to receive(:new).and_return(success_response_instance)
    end

    it 'calls conv_summary_from_freddy, send_freddy_feedback, and success_response' do
      stub_agent_deployed_on_portal(deployed: false)
      expect(handler).to receive(:conv_summary_from_freddy).ordered
      expect(handler).to receive(:send_freddy_feedback).ordered
      expect(handler).to receive(:success_response).ordered.and_return(expected_response)
      expect(handler.call).to eq(expected_response)
    end

    context 'when agent is deployed on portal' do
      before { stub_agent_deployed_on_portal(deployed: true) }

      it 'skips conv summary during call' do
        expect(ServiceBot::Freddy::ConvSummary).not_to receive(:new)
        expect(handler.call).to eq(expected_response)
      end
    end
  end

  describe '#send_freddy_feedback' do
    before do
      allow(Account).to receive(:current).and_return(account)
      allow(User).to receive(:current).and_return(user)
    end

    it 'instantiates and calls Freddy::Feedback with correct params' do
      expect(ServiceBot::Freddy::Feedback).to receive(:new).with(
        trace_id: 'trace-789',
        property: :click_raise_ticket,
        params: {
          is_helpful: 'true',
          event_source: 'support_portal',
          conversation_id: 'conv-456'
        }
      ).and_return(feedback_instance)
      expect(feedback_instance).to receive(:call)
      handler.send(:send_freddy_feedback)
    end
  end

  describe '#freddy_feedback_payload' do
    before do
      allow(Account).to receive(:current).and_return(account)
      allow(User).to receive(:current).and_return(user)
    end

    it 'returns payload with is_helpful, event_source, and conversation_id' do
      expect(handler.send(:freddy_feedback_payload)).to eq(
        is_helpful: 'true',
        event_source: 'support_portal',
        conversation_id: 'conv-456'
      )
    end
  end

  describe '#event_source' do
    before do
      allow(Account).to receive(:current).and_return(account)
      allow(User).to receive(:current).and_return(user)
    end

    context 'when channel_type is defined in EVENT_SOURCE' do
      it 'returns the mapped event source' do
        expect(handler.send(:event_source)).to eq('support_portal')
      end
    end

    context 'when channel_type is not in EVENT_SOURCE' do
      let(:params) { super().merge(channel_type: 'unknown') }
      before { allow(ServiceBot::EVENT_SOURCE).to receive(:[]).with(:unknown).and_return(nil) }
      it 'defaults to support_portal' do
        expect(handler.send(:event_source)).to eq('support_portal')
      end
    end
  end

  describe '#success_response' do
    before do
      allow(Account).to receive(:current).and_return(account)
      allow(User).to receive(:current).and_return(user)
      allow(handler).to receive(:wait_for_incident_form_fields).and_yield(true)
      allow(ServiceBot::ExperienceHandler::Portal::Response).to receive(:new).and_return(success_response_instance)
    end

    it 'calls Response with params and data' do
      expect(ServiceBot::ExperienceHandler::Portal::Response).to receive(:new).with(params, data: kind_of(Hash)).and_return(success_response_instance)
      expect(success_response_instance).to receive(:call).and_return(expected_response)
      expect(handler.send(:success_response)).to eq(expected_response)
    end
  end

  describe '#data' do
    before do
      allow(Account).to receive(:current).and_return(account)
      allow(User).to receive(:current).and_return(user)
    end

    context 'when prefilled_form_params returns a hash' do
      before { allow(handler).to receive(:wait_for_incident_form_fields).and_yield(true) }
      it 'returns redirect_url and payload' do
        expect(handler.send(:data)).to eq(
          redirect_url: 'support/tickets/new',
          payload: { description: 'VPN connection issues', subject: 'VPN Failure' }
        )
      end
    end

    context 'when prefilled_form_params returns nil' do
      before { allow(handler).to receive(:wait_for_incident_form_fields).and_yield(false) }
      it 'returns redirect_url with nil payload' do
        expect(handler.send(:data)).to eq(
          redirect_url: 'support/tickets/new',
          payload: nil
        )
      end
    end
  end

  describe '#conversation_id' do # Covers line 46
    before do
      allow(Account).to receive(:current).and_return(account)
      allow(User).to receive(:current).and_return(user)
    end

    it 'extracts conversation_id from params' do
      expect(handler.send(:conversation_id)).to eq('conv-456')
    end

    context 'when metadata is missing' do
      let(:params) { super().merge(metadata: {}) }
      it 'returns nil' do
        expect(handler.send(:conversation_id)).to be_nil
      end
    end
  end

  describe '#conv_summary_from_freddy' do # Covers lines 50–51
    before do
      allow(Account).to receive(:current).and_return(account)
      allow(User).to receive(:current).and_return(user)
    end

    it 'calls Freddy::ConvSummary with merged params when agent is not deployed on portal' do
      stub_agent_deployed_on_portal(deployed: false)

      expect(ServiceBot::Freddy::ConvSummary).to receive(:new).with(
        params: params.merge(conversation_id: 'conv-456')
      ).and_return(conv_summary_instance)
      expect(conv_summary_instance).to receive(:call)
      handler.send(:conv_summary_from_freddy)
    end

    it 'skips Freddy::ConvSummary when agent is deployed on portal' do
      stub_agent_deployed_on_portal(deployed: true)

      expect(ServiceBot::Freddy::ConvSummary).not_to receive(:new)
      handler.send(:conv_summary_from_freddy)
    end
  end

  describe '#prefilled_form_params' do # Covers line 54
    before do
      allow(Account).to receive(:current).and_return(account)
      allow(User).to receive(:current).and_return(user)
    end

    context 'when wait_for_incident_form_fields yields success' do
      before { allow(handler).to receive(:wait_for_incident_form_fields).and_yield(true) }
      it 'returns description and subject' do
        expect(handler.send(:prefilled_form_params)).to eq(
          description: 'VPN connection issues',
          subject: 'VPN Failure'
        )
      end
    end

    context 'when wait_for_incident_form_fields yields failure' do
      before { allow(handler).to receive(:wait_for_incident_form_fields).and_yield(false) }
      it 'returns nil' do
        expect(handler.send(:prefilled_form_params)).to be_nil
      end
    end
  end
end
