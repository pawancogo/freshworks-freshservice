# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePublicHandler, type: :unit do
  include TicketHelper

  before { @agent.make_current }
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  let(:ticket) { create_ticket(subject: 'Test ticket', status: Ticket::TicketField::TicketStatus::OPEN) }
  let(:params) do
    {
      ticket: ticket,
      channel_context: {
        scope: 'GROUP',
        channel_type: 'SLACK',
        channel_thread_id: '1234',
        channel_unique_id: 'ABCD1234',
        group_id: '5678',
        ext_channel_id: 'C123456',
        external_group_id: 'G123456',
        dm_thread_id: 'DM_123',
        fs_request_id: 'test-request-id'
      }.with_indifferent_access
    }.with_indifferent_access
  end

  describe '#call' do
    it 'posts ticket creation message to channel' do
      handler = ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePublicHandler.new(params: params)
      expect(handler).to receive(:post_ticket_create_message_in_channel).and_call_original
      expect(handler).to receive(:notify_user).and_call_original
      allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call)
      handler.call
    end

    context 'when slack_group_streaming is enabled' do
      it 'uses streaming handler to post message' do
        allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
        handler = ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePublicHandler.new(params: params)
        allow(handler).to receive(:post_or_update_message)
        allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call)
        handler.call
        expect(handler).to have_received(:post_or_update_message).with(hash_including(realm: 'slack')).once
      end

      it 'uses channel_context when building payload' do
        allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
        params_with_ref = params.deep_dup
        params_with_ref[:channel_context][:fs_request_id] = 'test-request-id'
        handler = ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePublicHandler.new(params: params_with_ref)
        allow(handler).to receive(:post_or_update_message)
        allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call)
        handler.call
        expect(handler).to have_received(:post_or_update_message).with(hash_including(realm: 'slack')).once
      end
    end

    context 'when slack_dm_thread_support is enabled' do
      it 'saves thread id and slack meta info' do
        allow(Account.current).to receive(:slack_dm_thread_support?).and_return(true)
        handler = ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePublicHandler.new(params: params)
        allow(handler).to receive(:sync_response_to_ticket)
        allow(handler).to receive(:close_auto_created_ticket)
        expect(ServiceBot::MessageDeliveredHandler::Notification).to receive(:new).and_return(double(call: true))
        servicebot_thread = double('ServicebotThread')
        expect(servicebot_thread).to receive(:update!).with(meta: { realm_id: anything })
        non_auto_ticket_scope = double('NonAutoTicketScope')
        allow(non_auto_ticket_scope).to receive(:find_by).and_return(servicebot_thread)
        allow(ServicebotThread).to receive(:non_auto_ticket).and_return(non_auto_ticket_scope)
        allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call)
        handler.call
      end
    end
  end

  describe '#incident_reply' do
    it 'formats ticket details with subject truncation' do
      handler = ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePublicHandler.new(params: params)
      allow(ticket).to receive(:as_blueprint).and_return({
        human_display_id: '123',
        subject: 'A very long subject that needs to be truncated for display',
        ticket_link: 'https://example.com/ticket/123'
      })
      result = handler.send(:incident_reply)
      expect(result).to include('#123')
      expect(result).to include('https://example.com/ticket/123')
    end

    it 'handles nil subject gracefully with safe navigation' do
      handler = ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePublicHandler.new(params: params)
      allow(ticket).to receive(:as_blueprint).and_return({
        human_display_id: '123',
        subject: nil,
        ticket_link: 'https://example.com/ticket/123'
      })
      expect { handler.send(:incident_reply) }.not_to raise_error
    end
  end

  describe '#close_auto_created_ticket' do
    context 'when va_auto_incident_creation is disabled' do
      it 'does not close auto ticket' do
        handler = ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePublicHandler.new(params: params)
        allow(handler).to receive(:va_auto_incident_creation_enabled?).and_return(false)
        expect(handler).not_to receive(:auto_ticket)
        handler.send(:close_auto_created_ticket)
      end
    end

    context 'when va_auto_incident_creation is enabled' do
      it 'closes the auto ticket when it exists' do
        auto_ticket = create_ticket(status: Ticket::TicketField::TicketStatus::OPEN)
        handler = ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePublicHandler.new(params: params)
        allow(handler).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        allow(handler).to receive(:auto_ticket).and_return(auto_ticket)

        handler.send(:close_auto_created_ticket)
        expect(auto_ticket.reload.status).to eq(Ticket::TicketField::TicketStatus::CLOSED)
      end

      it 'handles nil auto_ticket gracefully with safe navigation' do
        handler = ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePublicHandler.new(params: params)
        allow(handler).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        allow(handler).to receive(:auto_ticket).and_return(nil)

        expect { handler.send(:close_auto_created_ticket) }.not_to raise_error
      end
    end
  end
end
