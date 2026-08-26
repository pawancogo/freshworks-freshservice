# frozen_string_literal: true

require 'spec_helper'
require_relative '../payload_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group::RaiseTicket, type: :controller do
  include GchatStaticActionsPayloadHelper

  before do
    allow(User).to receive(:current).and_return(instance_double(User, email: 'sample@freshservice.com'))
    allow(ServiceBot::Gchat::RaiseTicketPortalUrl).to receive(:build).and_return('https://example.com/raise')
  end

  describe '#call' do
    it 'posts report_incident message in channel once' do
      conv_summary = instance_double(ServiceBot::Freddy::ConvSummary, call: nil)
      allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(conv_summary)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

      described_class.new(params: static_action_params(action: 'report_incident')).call

      expect(ServiceBot::Actions::PostMessage).to have_received(:new).once
      expect(conv_summary).to have_received(:call)
    end

    it 'builds raise_a_ticket_payload with gchat_static_raise_a_ticket template' do
      allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(instance_double(ServiceBot::Freddy::ConvSummary, call: nil))
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_call_original

      params = static_action_params(action: 'report_incident')
      static_actions = described_class.new(params: params)
      static_actions.call

      expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
        context: hash_including(channel_type: 'gchat', group_id: '33000005005'),
        template: :gchat_static_raise_a_ticket,
        template_params: hash_including(
          :raise_ticket_portal_url,
          :parent_thread_id,
          group_id: '33000005005',
          channel_unique_id: 'gchat-workspace-123',
          trace_id: params[:message_id],
          query_text: params[:query_text][0..500],
          conversation_id: params[:conversation_id]
        )
      ).once
    end

    context 'when channel_thread_id is nil' do
      it 'falls back to channel_message_id for parent_thread_id' do
        allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(instance_double(ServiceBot::Freddy::ConvSummary, call: nil))
        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_call_original

        params = static_action_params(action: 'report_incident')
        params[:channel_context][:channel_thread_id] = nil
        params[:channel_context][:channel_message_id] = 'fallback-msg-id'

        described_class.new(params: params).call

        expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
          context: anything,
          template: :gchat_static_raise_a_ticket,
          template_params: hash_including(parent_thread_id: 'fallback-msg-id')
        ).once
      end
    end
  end
end
