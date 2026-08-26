# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Unknown::AgentHandoverHandler, type: :unit do
  # Create a dummy class including the module so we can test its instance methods
  let(:dummy_class) do
    Class.new do
      include ServiceBot::FreddyCallbackHandlers::Unknown::AgentHandoverHandler
    end
  end

  subject(:handler) { dummy_class.new }

  let(:channel_context) do
    {
      channel_type: 'SLACK',
      group_id: 'G123',
      channel_unique_id: 'C456',
      channel_thread_id: 'T789',
      channel_message_id: 'M999'
    }
  end

  let(:params) do
    {
      message_id: 'trace-abc',
      conversation_id: 'conv-123',
      query_text: 'Need help with VPN access',
      channel_context: channel_context,
      responses: [
        {
          intent_meta: {
            status: status_value
          }
        }
      ]
    }
  end

  let(:status_value) { 'AGENT_HANDOVER' }

  before do
    # Stub i18n translations
    allow(I18n).to receive(:t).and_call_original
    allow(I18n).to receive(:t).with('answer_bot.templates.agent_handover_message', anything).and_return('Agent handover message')
    allow(I18n).to receive(:t).with('answer_bot.templates.get_live_agent_help').and_return('Get live agent help')

    # Stub methods from ChannelContext
    allow(handler).to receive(:get_video_call_link).and_return('https://zoom.example.com/abc')
    allow(handler).to receive(:get_video_link_text).and_return('Zoom Meeting')

    allow(Account.current).to receive(:mee_agent_live_handover?).and_return(true)

  end

  describe '#handle_agent_handover' do
    context 'when status is AGENT_HANDOVER' do
      it 'calls post_agent_handover_response with correct params' do
        expect(handler).to receive(:post_agent_handover_response)
        handler.handle_agent_handover('CHANNEL', params)
      end
    end

    context 'when status is not AGENT_HANDOVER' do
      let(:status_value) { 'COMPLETED' }

      it 'does not call post_agent_handover_response' do
        expect(handler).not_to receive(:post_agent_handover_response)
        handler.handle_agent_handover('CHANNEL', params)
      end
    end
  end

  describe '#agent_handover_status?' do
    it 'returns true when status is AGENT_HANDOVER' do
      handler.instance_variable_set(:@params, params)
      expect(handler.send(:agent_handover_status?)).to eq(true)
    end

    it 'returns false when status is not AGENT_HANDOVER' do
      params[:responses][0][:intent_meta][:status] = 'DONE'
      handler.instance_variable_set(:@params, params)
      expect(handler.send(:agent_handover_status?)).to eq(false)
    end
  end

  describe '#action_id_for_scope' do
    it 'returns group help action id for scope channel' do
      handler.instance_variable_set(:@scope, 'channel')
      expect(handler.send(:action_id_for_scope)).to eq('FS_SERVICE_BOT_SLACK_AGENT_LIVE_HELP_IN_GROUP')
    end

    it 'returns dm action id for nil scope' do
      handler.instance_variable_set(:@scope, nil)
      expect(handler.send(:action_id_for_scope)).to eq('FS_SERVICE_BOT_SLACK_AGENT_LIVE_HELP_IN_DM')
    end

    it 'returns dm action id for other scope' do
      handler.instance_variable_set(:@scope, 'dm')
      expect(handler.send(:action_id_for_scope)).to eq('FS_SERVICE_BOT_SLACK_AGENT_LIVE_HELP_IN_DM')
    end
  end

  describe '#template_params' do
    before do
      handler.instance_variable_set(:@params, params)
      handler.instance_variable_set(:@scope, 'channel')
    end

    it 'returns expected template parameters' do
      result = handler.send(:template_params)
      expect(result[:message]).to include('Agent handover message')
      expect(result[:action_id]).to eq('FS_SERVICE_BOT_SLACK_AGENT_LIVE_HELP_IN_GROUP')
      expect(result[:button_name]).to eq('Get live agent help')
      expect(result[:video_call_link]).to eq('https://zoom.example.com/abc')
      expect(result[:group_id]).to eq('G123')
      expect(result[:channel_unique_id]).to eq('C456')
      expect(result[:trace_id]).to eq('trace-abc')
      expect(result[:conversation_id]).to eq('conv-123')
      expect(result[:query_text]).to eq('Need help with VPN access')
    end
  end

  describe '#parent_thread_id' do
    before { handler.instance_variable_set(:@params, params) }

    it 'returns thread id when present' do
      expect(handler.send(:parent_thread_id)).to eq('T789')
    end

    it 'falls back to message id if thread id missing' do
      params[:channel_context].delete(:channel_thread_id)
      expect(handler.send(:parent_thread_id)).to eq('M999')
    end
  end

  describe '#trace_id' do
    it 'returns message_id from params' do
      handler.instance_variable_set(:@params, params)
      expect(handler.send(:trace_id)).to eq('trace-abc')
    end
  end

  describe '#status' do
    it 'returns intent_meta status from params' do
      handler.instance_variable_set(:@params, params)
      expect(handler.send(:status)).to eq('AGENT_HANDOVER')
    end
  end

  describe '#post_agent_handover_response' do
    before do
      handler.instance_variable_set(:@params, params)
      handler.instance_variable_set(:@scope, 'channel')
    end

    it 'creates and calls PostMessage with payload' do
      payload_double = instance_double(ServiceBot::Actions::MessagePayloadFactory, channel_payload: { text: 'mock' })
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new)
        .and_return(payload_double)

      post_msg_double = instance_double(ServiceBot::Actions::PostMessage, call: true)
      expect(ServiceBot::Actions::PostMessage).to receive(:new)
        .with(payload: { text: 'mock' })
        .and_return(post_msg_double)

      handler.send(:post_agent_handover_response)
    end

    context 'when slack_group_streaming is enabled' do
      it 'uses streaming handler to post agent handover response' do
        allow_any_instance_of(Account).to receive(:slack_group_streaming?).and_return(true)
        mock_payload = { text: 'mock', realm: 'slack' }
        allow(handler).to receive(:create_agent_handover_response).and_return(mock_payload)
        expect(handler).to receive(:post_or_update_message).with(mock_payload)
        handler.send(:post_agent_handover_response)
      end

      it 'uses channel_context when creating response payload' do
        allow_any_instance_of(Account).to receive(:slack_group_streaming?).and_return(true)
        allow(handler).to receive(:channel_context).and_return(params[:channel_context])
        allow(handler).to receive(:post_or_update_message)

        handler.send(:post_agent_handover_response)
        expect(handler).to have_received(:channel_context)
      end
    end
  end

  describe '#template_params' do
    include TicketHelper

    before do
      handler.instance_variable_set(:@params, params)
      handler.instance_variable_set(:@scope, 'channel')
      @agent.make_current
    end

    context 'when scope is channel and va_auto_incident_creation_enabled' do
      it 'includes auto_ticket when slack_thread exists' do
        ticket = create_ticket(status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id)
        slack_thread = double('SlackThread', threadable: ticket)
        allow(handler).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        allow(handler).to receive(:slack_thread).and_return(slack_thread)

        result = handler.send(:template_params)
        expect(result[:auto_ticket]).to eq(ticket)
      end

      it 'handles nil slack_thread gracefully with safe navigation' do
        allow(handler).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        allow(handler).to receive(:slack_thread).and_return(nil)

        result = handler.send(:template_params)
        expect(result[:auto_ticket]).to be_nil
      end
    end
  end
end
