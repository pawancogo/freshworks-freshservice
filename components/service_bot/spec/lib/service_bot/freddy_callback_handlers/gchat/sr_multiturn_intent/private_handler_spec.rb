# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::SrMultiturnIntent::PrivateHandler, type: :controller do
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def service_request_multiturn_params(options = {})
    {
      product: 'freshservice',
      advice_callback_url: 'https://example.com/answer_bot/freddy/gchat/intent',
      account_id: '1',
      group_id: '1000001738',
      query_text: 'test',
      query_text_locale: 'en',
      conversation_id: 'a14cda08-37e5-488b-8617-ff890519a727',
      message_id: '1632490670.001600',
      channel_type: 'chat',
      channel_product: 'gchat',
      channel_context: {
        user_email: @agent.email,
        channel_id: 7839866231326568286,
        channel_type: 'GCHAT',
        account_id: 26663,
        request_id: '39796dd6-a812-4c4d-a284-99f716cd1fd9',
        portal_id: 1000001738,
        recieved_at: 1632490671197,
        fs_request_id: 'ae0c2daf-ce9b-9163-92d0-b8cf2e0806c6',
        user_id: 1000036334,
        event_type: 'message_received',
        scope: options[:scope] || 'DM',
        group_id: options[:group_id] || nil,
        channel_thread_id: options[:channel_thread_id] || nil
      },
      responses: [
        {
          intent_type: 'service_request_multiturn',
          nlu_intent: 'service_items',
          intent_meta: {
            service_item_id: '123',
            status: 'FORM_FILLING_IN_PROGRESS',
            fields: [
              { name: 'one_piece', value: 'monkey.d.luffy' }
            ]
          },
          message_text: 'I have found these services items from my library. Please select one to proceed.'
        }
      ],
      id: 'gchat'
    }.with_indifferent_access
  end

  describe '#call' do
    before { @agent.make_current }

    context 'when scope is GROUP' do
      it 'posts an in-channel "check DM" nudge, sets va scope switch metadata, and posts multiturn message with reference_id' do
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        payload = service_request_multiturn_params(scope: 'GROUP', group_id: '1222', channel_thread_id: '122.33334')
        context_builder_double = double('ContextSwitchMessageBuilder', call: 'context message')
        post_message_double = double('PostMessage', call: 'success')
        va_data_store_double = double('VaContextSwitchDataStore', call: nil)
        channel_payload = { channel_payload: true }
        dm_payload = { reference_id: 'ref-123' }

        expect(ServiceBot::Gchat::SrChannelScope).not_to receive(:new)
        expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).not_to receive(:new)
        expect(ServiceBot::VaContextSwitchDataStore).to receive(:new).with(params: payload).and_return(va_data_store_double)
        expect(ServiceBot).to receive(:va_scope_switch_ref_id).with(payload[:conversation_id]).and_return('ref-123')
        expect(ServiceBot::FreddyCallbackHandlers::Gchat::ContextSwitchMessageBuilder).to receive(:new).with(params: payload).and_return(context_builder_double)
        allow(BaseRedis).to receive(:get_key).and_return(nil)
        expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
          context: payload[:channel_context],
          template: :gchat_simple_message,
          template_params: hash_including(:message)
        ).and_return(double(channel_payload: channel_payload))
        expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
          hash_including(template: :gchat_sr_simple_message)
        ).and_return(double(dm_payload: dm_payload))
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: channel_payload).and_return(post_message_double)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: dm_payload).and_return(post_message_double)

        described_class.new(params: payload).call
      end

      it 'PUT-updates the in-channel typing card with the "check DM" copy and POSTs the multiturn response fresh to the DM when a stream_id is cached' do
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
        payload = service_request_multiturn_params(scope: 'GROUP', group_id: '1222', channel_thread_id: '122.33334')
        cached_stream_id = 'spaces/AAQA7i3l0LY/messages/DpxD7j_UuEc.4MtoxW4vzkU'
        channel_payload = { channel_payload: true }
        dm_payload = { reference_id: nil }
        update_message_double = double('UpdateMessage', call: 'success')
        post_message_double = double('PostMessage', call: 'success')

        allow(ServiceBot::FreddyCallbackHandlers::Gchat::ContextSwitchMessageBuilder).to receive(:new).and_return(double(call: 'context message'))
        allow(ServiceBot).to receive(:va_scope_switch_ref_id).and_return(nil)
        # Mirror real Redis: +get_key+ returns the cached typing-card id until
        # +remove_key+ is called (by +clear_stream_id+ inside the first
        # +post_or_update_message+ call), after which it returns +nil+. Driving
        # the mock from +remove_key+ instead of an +and_return+ sequence keeps
        # us correct regardless of how many times callers re-read the key
        # while building payloads.
        key_present = true
        allow(BaseRedis).to receive(:get_key) { key_present ? cached_stream_id : nil }
        expect(BaseRedis).to receive(:remove_key).once { key_present = false }
        expect(ServiceBot::Actions::UpdateMessage).to receive(:new).with(
          payload: channel_payload.merge(stream_id: cached_stream_id)
        ).and_return(update_message_double)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: dm_payload).and_return(post_message_double)
        expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
          context: payload[:channel_context],
          template: :gchat_simple_message,
          template_params: hash_including(:message)
        ).and_return(double(channel_payload: channel_payload))
        expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
          hash_including(template: :gchat_sr_simple_message)
        ).and_return(double(dm_payload: dm_payload))
        allow(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).to receive(:new).and_return(double('FreddyContextSwitchEvent', call: nil))

        described_class.new(params: payload).call
      end
    end

    context 'when scope is DM' do
      it 'skips the in-channel "check DM" nudge and posts the multiturn response without reference_id or VaContextSwitchDataStore' do
        payload = service_request_multiturn_params(scope: 'DM')
        context_builder_double = double('ContextSwitchMessageBuilder', call: nil)
        post_message_double = double('PostMessage', call: 'success')
        dm_payload = { reference_id: nil }

        expect(ServiceBot::Gchat::SrChannelScope).not_to receive(:new)
        expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).to receive(:new).with(params: payload).and_return(double('FreddyContextSwitchEvent', call: nil))
        expect(ServiceBot::VaContextSwitchDataStore).not_to receive(:new)
        expect(ServiceBot).not_to receive(:va_scope_switch_ref_id)
        expect(ServiceBot::FreddyCallbackHandlers::Gchat::ContextSwitchMessageBuilder).to receive(:new).with(params: payload).and_return(context_builder_double)
        allow(BaseRedis).to receive(:get_key).and_return(nil)
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(double(dm_payload: dm_payload))
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: dm_payload).and_return(post_message_double)

        described_class.new(params: payload).call
      end
    end

    context 'when message_text contains newlines' do
      it 'normalizes newlines to paragraph breaks for MessagePayloadFactory' do
        payload = service_request_multiturn_params(scope: 'DM')
        payload[:responses].first[:message_text] = "Line one\nLine two"
        allow(ServiceBot::FreddyCallbackHandlers::Gchat::ContextSwitchMessageBuilder).to receive(:new).and_return(double(call: nil))
        allow(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).to receive(:new).and_return(double(call: nil))
        allow(BaseRedis).to receive(:get_key).and_return(nil)

        expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
          hash_including(
            template: :gchat_sr_simple_message,
            template_params: hash_including(message: "Line one\n\nLine two")
          )
        ).and_return(double(dm_payload: {}))

        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: {}).and_return(double(call: 'success'))

        described_class.new(params: payload).call
      end
    end
  end
end
