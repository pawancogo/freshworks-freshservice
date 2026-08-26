# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::CreateServiceRequest::ConfirmationMessagePublicHandler, type: :controller do
  include TicketHelper

  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  before { @agent.make_current }

  let(:ticket) { create_ticket(subject: 'Printer request', status: Ticket::TicketField::TicketStatus::OPEN) }
  let(:params) do
    {
      conversation_id: 'conv-456',
      message_id: 'msg-trace-2',
      query_text: 'printer request',
      channel_context: {
        scope: 'GROUP',
        channel_type: 'GCHAT',
        user_email: @agent.email,
        account_id: Account.current.id,
        group_id: 'group-77',
        channel_unique_id: 'gchat-ws',
        channel_message_id: 'msg-2',
        channel_thread_id: nil,
        fs_request_id: 'test-request-id'
      }.with_indifferent_access,
      ticket: ticket,
      item_name: 'Printer'
    }.with_indifferent_access
  end

  describe '#call' do
    it 'posts ticket creation message to channel' do
      handler = described_class.new(params: params)
      expect(handler).to receive(:post_ticket_create_message_in_channel).and_call_original
      allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call)
      handler.call
    end
  end

  describe '#ticket_confirmation_params (private)' do
    it 'returns message hash with HTML ticket link' do
      handler = described_class.new(params: params)
      result = handler.send(:ticket_confirmation_params)
      expect(result[:message]).to include(ticket.human_display_id.to_s)
    end

    it 'returns empty ticket_link when human_display_id is blank' do
      handler = described_class.new(params: params)
      allow(handler).to receive(:ticket_details).and_return({ human_display_id: nil, ticket_link: 'https://example.com', subject: 'Test' })
      result = handler.send(:ticket_confirmation_params)
      expect(result[:message]).not_to include('<a href=')
    end
  end

  describe '#ticket_details (private)' do
    it 'returns symbolized blueprint hash from ticket' do
      handler = described_class.new(params: params)
      result = handler.send(:ticket_details)
      expect(result).to have_key(:human_display_id)
      expect(result).to have_key(:ticket_link)
    end

    it 'is memoized' do
      handler = described_class.new(params: params)
      first = handler.send(:ticket_details)
      second = handler.send(:ticket_details)
      expect(first).to equal(second)
    end
  end

  describe 'streaming behaviour for ticket confirmation' do
    # NOTE: build the ticket and freeze the params hash BEFORE installing the BaseRedis mocks,
    # otherwise the wide `BaseRedis.get_key` stub intercepts unrelated cache lookups that happen
    # while `create_ticket` provisions the requester (account/portal/user caches), which leaves
    # the user without an id and explodes inside `add_new_user`'s `reload`.
    let(:stream_id) { 'gchat-stream-id-public-1' }
    let(:streaming_ticket) { create_ticket(subject: 'Printer request', status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id) }
    let(:streaming_params) do
      {
        conversation_id: 'conv-456',
        message_id: 'msg-trace-2',
        query_text: 'printer request',
        channel_context: {
          scope: 'GROUP',
          channel_type: 'GCHAT',
          user_email: @agent.email,
          account_id: Account.current.id,
          group_id: 'group-77',
          channel_unique_id: 'gchat-ws',
          channel_message_id: 'msg-2',
          channel_thread_id: nil,
          fs_request_id: 'test-request-id'
        }.with_indifferent_access,
        ticket: streaming_ticket,
        item_name: 'Printer'
      }.with_indifferent_access
    end

    context 'when a stream_id is cached for the loading message' do
      it 'replaces the loading message via UpdateMessage with the cached stream_id and clears the redis key' do
        payload = streaming_params # force ticket + params materialisation before BaseRedis is stubbed
        channel_payload = { channel_payload: true }
        update_message_double = double('UpdateMessage', call: 'updated')

        expect(BaseRedis).to receive(:get_key).with(a_string_including('TYPING:test-request-id')).at_least(:once).and_return(stream_id)
        expect(BaseRedis).to receive(:remove_key).with(a_string_including('TYPING:test-request-id'))
        expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
          hash_including(template: :gchat_simple_message, context: hash_including(stream_id: stream_id))
        ).and_return(double(channel_payload: channel_payload))
        expect(ServiceBot::Actions::UpdateMessage).to receive(:new).with(payload: channel_payload.merge(stream_id: stream_id)).and_return(update_message_double)
        expect(ServiceBot::Actions::PostMessage).not_to receive(:new)

        described_class.new(params: payload).call
      end
    end

    context 'when no stream_id is cached for the loading message' do
      it 'falls back to PostMessage with the channel context (no stream_id merged)' do
        payload = streaming_params # force ticket + params materialisation before BaseRedis is stubbed
        channel_payload = { channel_payload: true }
        post_message_double = double('PostMessage', call: 'posted')

        allow(BaseRedis).to receive(:get_key).with(a_string_including('TYPING:test-request-id')).and_return(nil)
        expect(BaseRedis).not_to receive(:remove_key)
        expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
          hash_including(template: :gchat_simple_message, context: payload[:channel_context])
        ).and_return(double(channel_payload: channel_payload))
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: channel_payload).and_return(post_message_double)
        expect(ServiceBot::Actions::UpdateMessage).not_to receive(:new)

        described_class.new(params: payload).call
      end
    end
  end
end
