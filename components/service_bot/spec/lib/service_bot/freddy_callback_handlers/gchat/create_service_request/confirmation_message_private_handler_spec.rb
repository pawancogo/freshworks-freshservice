# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::CreateServiceRequest::ConfirmationMessagePrivateHandler, type: :unit do
  include TicketHelper

  before do
    Account.current.main_portal_from_cache.make_current
  end

  def base_params(options = {})
    item = options[:item] || double('Item', id: 1)
    {
      product: 'freshservice',
      account_id: Account.current.id.to_s,
      query_text: 'I need a laptop',
      conversation_id: 'a14cda08-37e5-488b-8617-ff890519a727',
      message_id: 'msg-trace-1',
      channel_type: 'chat',
      channel_product: 'gchat',
      channel_context: {
        user_email: @agent.email,
        channel_type: 'GCHAT',
        account_id: Account.current.id,
        scope: options[:scope] || 'DM',
        group_id: options[:group_id],
        channel_unique_id: 'spaces/AAAAxxx',
        channel_message_id: 'spaces/AAAAxxx/messages/m1',
        channel_thread_id: options[:channel_thread_id],
        dm_thread_id: options[:dm_thread_id],
        external_group_id: options[:external_group_id],
        ext_channel_id: options[:ext_channel_id],
        fs_request_id: 'ae0c2daf-ce9b-9163-92d0-b8cf2e0806c6'
      },
      responses: [
        {
          intent_type: 'create_service_request',
          nlu_intent: 'service_items',
          intent_meta: {
            service_item_id: item.id,
            status: :INVALID,
            fields: [{ name: 'one_piece', value: 'monkey.d.luffy' }]
          }
        }
      ],
      id: 'gchat',
      success_message: 'Your request has been created.'
    }.with_indifferent_access
  end

  context 'when scope is GROUP' do
    it 'posts the in-channel "check DM" nudge, the context switch message and the ticket confirmation message to DM (no SrChannelScope delegation)' do
      @agent.make_current
      item = double('Item', id: 1)
      ticket = create_ticket({ status: 2, requester_id: @agent.id })
      payload = base_params(item: item, scope: 'GROUP').merge(ticket: ticket)
      allow(BaseRedis).to receive(:get_key).and_return(nil)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('PostMessage', call: {})).exactly(3).times
      expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).to receive(:new).with(params: payload).and_return(double('FreddyContextSwitchEvent', call: {}))
      expect(ServiceBot::Gchat::SrChannelScope).not_to receive(:new)
      described_class.new(params: payload).call
    end
  end

  context 'when scope is DM' do
    it 'skips the in-channel nudge / scope switch and posts the ticket confirmation to DM' do
      @agent.make_current
      item = double('Item', id: 1)
      ticket = create_ticket({ status: 2, requester_id: @agent.id })
      payload = base_params(item: item, scope: 'DM').merge(ticket: ticket)
      allow(BaseRedis).to receive(:get_key).and_return(nil)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('PostMessage', call: {}))
      expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).to receive(:new).with(params: payload).and_return(double('FreddyContextSwitchEvent', call: {}))
      expect(ServiceBot::Gchat::SrChannelScope).not_to receive(:new)
      expect(ServiceBot::FreddyCallbackHandlers::Gchat::ContextSwitchMessageBuilder).not_to receive(:new)
      described_class.new(params: payload).call
    end
  end

  context 'when dm_thread_support_enabled? is true (GROUP + va_summarize)' do
    it 'skips posting context switch event and sets redis metadata' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      item = double('Item', id: 1)
      ticket = create_ticket({ status: 2, requester_id: @agent.id })
      payload = base_params(item: item, scope: 'GROUP', dm_thread_id: '12345', external_group_id: '4567').merge(ticket: ticket)
      allow(BaseRedis).to receive(:get_key).and_return(nil)
      expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).not_to receive(:new)
      expect_any_instance_of(ServiceBot::VaContextSwitchDataStore).to receive(:call)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: {}))
      expect(ServiceBot::Gchat::SrChannelScope).not_to receive(:new)
      described_class.new(params: payload).call
    end
  end

  context 'streaming with cached stream_id (group-scope context switch)' do
    it 'PUT-updates the in-channel typing card with the "check DM" copy, clears the stream_id, and POSTs the context switch + ticket confirmation fresh to the DM' do
      @agent.make_current
      item = double('Item', id: 1)
      ticket = create_ticket({ status: 2, requester_id: @agent.id })
      payload = base_params(item: item, scope: 'GROUP').merge(ticket: ticket)
      cached_stream_id = 'spaces/AAQA7i3l0LY/messages/DpxD7j_UuEc.4MtoxW4vzkU'
      channel_payload = { channel_payload: true }
      update_message_double = double('UpdateMessage', call: 'updated')
      post_message_double = double('PostMessage', call: 'success')

      # Mirror real Redis: +get_key+ returns the cached typing-card id until
      # +remove_key+ is called (by +clear_stream_id+ inside the first
      # +post_or_update_message+ call), after which it returns +nil+. Driving
      # the mock from +remove_key+ instead of an +and_return+ sequence keeps
      # us correct regardless of how many times callers re-read the key
      # while building payloads.
      key_present = true
      allow(BaseRedis).to receive(:get_key) { key_present ? cached_stream_id : nil }
      expect(BaseRedis).to receive(:remove_key).with(a_string_including('TYPING:ae0c2daf-ce9b-9163-92d0-b8cf2e0806c6')) { key_present = false }
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        context: payload[:channel_context],
        template: :gchat_simple_message,
        template_params: hash_including(:message)
      ).and_return(double(channel_payload: channel_payload))
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(double(dm_payload: { dm_payload: true }, channel_payload: { channel_payload: true }))
      expect(ServiceBot::Actions::UpdateMessage).to receive(:new).with(
        payload: channel_payload.merge(stream_id: cached_stream_id)
      ).and_return(update_message_double)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).at_least(:once).and_return(post_message_double)
      expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).to receive(:new).and_return(double('FreddyContextSwitchEvent', call: {}))
      expect(ServiceBot::Gchat::SrChannelScope).not_to receive(:new)

      described_class.new(params: payload).call
    end
  end

  describe '#ticket_reference_id (private)' do
    it 'returns nil reference_id for DM scope' do
      @agent.make_current
      item = double('Item', id: 1)
      ticket = create_ticket({ status: 2, requester_id: @agent.id })
      payload = base_params(item: item, scope: 'DM').merge(ticket: ticket)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: {}))
      obj = described_class.new(params: payload)
      expect(obj.send(:ticket_reference_id)[:reference_id]).to be_nil
    end
  end

  describe '#gchat_ticket_confirmation_params (private)' do
    it 'returns message hash with ticket display_id' do
      @agent.make_current
      item = double('Item', id: 1)
      ticket = create_ticket({ status: 2, requester_id: @agent.id })
      payload = base_params(item: item).merge(ticket: ticket)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: {}))
      handler = described_class.new(params: payload)
      result = handler.send(:gchat_ticket_confirmation_params)
      expect(result[:message]).to include(ticket.human_display_id.to_s)
    end

    it 'returns empty ticket_link when human_display_id is blank' do
      @agent.make_current
      item = double('Item', id: 1)
      ticket = create_ticket({ status: 2, requester_id: @agent.id })
      payload = base_params(item: item).merge(ticket: ticket)
      handler = described_class.new(params: payload)
      allow(handler).to receive(:ticket_details).and_return({ human_display_id: nil, ticket_link: 'https://example.com', subject: 'Test' })
      result = handler.send(:gchat_ticket_confirmation_params)
      expect(result[:message]).not_to include('<a href=')
    end
  end

  describe '#va_scope_switch_ref_id (private)' do
    it 'returns reference_id with scope switch ID for GROUP scope' do
      @agent.make_current
      item = double('Item', id: 1)
      ticket = create_ticket({ status: 2, requester_id: @agent.id })
      payload = base_params(item: item, scope: 'GROUP').merge(ticket: ticket)
      handler = described_class.new(params: payload)
      allow(ServiceBot).to receive(:va_scope_switch_ref_id).with('a14cda08-37e5-488b-8617-ff890519a727').and_return('scope-switch-123')
      result = handler.send(:va_scope_switch_ref_id)
      expect(result[:reference_id]).to eq('scope-switch-123')
    end

    it 'returns nil reference_id for DM scope' do
      @agent.make_current
      item = double('Item', id: 1)
      ticket = create_ticket({ status: 2, requester_id: @agent.id })
      payload = base_params(item: item, scope: 'DM').merge(ticket: ticket)
      handler = described_class.new(params: payload)
      result = handler.send(:va_scope_switch_ref_id)
      expect(result[:reference_id]).to be_nil
    end
  end

  describe '#context_switch_message (private)' do
    it 'delegates to ContextSwitchMessageBuilder' do
      @agent.make_current
      item = double('Item', id: 1)
      ticket = create_ticket({ status: 2, requester_id: @agent.id })
      payload = base_params(item: item, scope: 'GROUP').merge(ticket: ticket)
      allow(ServiceBot::FreddyCallbackHandlers::Gchat::ContextSwitchMessageBuilder).to receive(:new).and_return(
        double('Builder', call: 'Check DM')
      )
      handler = described_class.new(params: payload)
      expect(handler.send(:context_switch_message)).to eq('Check DM')
    end
  end

  describe 'streaming behaviour for ticket confirmation' do
    let(:stream_id) { 'gchat-stream-id-1' }

    before do
      @agent.make_current
      allow(ServiceBot::Gchat::SrChannelScope).to receive(:new).and_return(double('SrChannelScope', call: nil))
      allow(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).to receive(:new).and_return(double('FreddyContextSwitchEvent', call: nil))
    end

    context 'when a stream_id is cached for the loading message' do
      it 'replaces the loading message via UpdateMessage with the cached stream_id and clears the redis key' do
        item = double('Item', id: 1)
        ticket = create_ticket({ status: 2, requester_id: @agent.id })
        payload = base_params(item: item, scope: 'DM').merge(ticket: ticket)
        sr_payload = { dm_payload: true }

        update_message_double = double('UpdateMessage', call: 'updated')
        expect(BaseRedis).to receive(:get_key).at_least(:once).and_return(stream_id)
        expect(BaseRedis).to receive(:remove_key).with(a_string_including('TYPING:ae0c2daf-ce9b-9163-92d0-b8cf2e0806c6'))
        expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
          hash_including(template: :gchat_simple_message, context: hash_including(stream_id: stream_id))
        ).and_return(double(dm_payload: sr_payload))
        expect(ServiceBot::Actions::UpdateMessage).to receive(:new).with(payload: sr_payload.merge(stream_id: stream_id)).and_return(update_message_double)
        expect(ServiceBot::Actions::PostMessage).not_to receive(:new)

        described_class.new(params: payload).call
      end
    end

    context 'when no stream_id is cached for the loading message' do
      it 'falls back to PostMessage with the channel context (no stream_id merged)' do
        item = double('Item', id: 1)
        ticket = create_ticket({ status: 2, requester_id: @agent.id })
        payload = base_params(item: item, scope: 'DM').merge(ticket: ticket)
        sr_payload = { dm_payload: true }

        post_message_double = double('PostMessage', call: 'posted')
        allow(BaseRedis).to receive(:get_key).and_return(nil)
        expect(BaseRedis).not_to receive(:remove_key)
        expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
          hash_including(template: :gchat_simple_message, context: payload[:channel_context])
        ).and_return(double(dm_payload: sr_payload))
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: sr_payload).and_return(post_message_double)
        expect(ServiceBot::Actions::UpdateMessage).not_to receive(:new)

        described_class.new(params: payload).call
      end
    end
  end
end
