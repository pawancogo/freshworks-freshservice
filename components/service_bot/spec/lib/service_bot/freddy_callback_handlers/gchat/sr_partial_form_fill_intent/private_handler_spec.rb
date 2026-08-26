# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFillIntent::PrivateHandler, type: :controller do
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def params(options = {})
    {
      product: 'freshservice',
      advice_callback_url: 'https://example.com/answer_bot/freddy/gchat/intent',
      account_id: '1',
      group_id: '1000001738',
      query_text: 'book a meeting room',
      query_text_locale: 'en',
      conversation_id: 'a14cda08-37e5-488b-8617-ff890519a727',
      message_id: '1632490670.001600',
      channel_type: 'chat',
      channel_product: 'gchat',
      channel_context: {
        channel_unique_id: 'gchat-space-123',
        user_email: @agent.email,
        channel_id: 7839866231326568286,
        channel_type: 'GCHAT',
        account_id: 26663,
        request_id: '39796dd6-a812-4c4d-a284-99f716cd1fd9',
        portal_id: 1000001738,
        fs_request_id: 'ae0c2daf-ce9b-9163-92d0-b8cf2e0806c6',
        user_id: 1000036334,
        event_type: 'message_received',
        scope: options[:scope] || 'DM',
        group_id: options[:group_id],
        channel_thread_id: options[:channel_thread_id]
      },
      responses: [
        {
          intent_type: 'create_service_request_partial_form',
          nlu_intent: 'service_items',
          intent_meta: {
            service_item_id: '1',
            fields: [
              { name: 'cf_room_number_name', value: 'meeting room 23' },
              { name: 'cf_from', value: '2023-12-12T15:00:00' }
            ]
          }
        }
      ],
      id: 'gchat'
    }.with_indifferent_access
  end

  describe '#call' do
    context 'when scope is DM' do
      # Happy Scenario: no channel ask_user_to_check_dm; FreddyContextSwitchEvent may be instantiated (see handler source).
      it 'posts form fill response to DM only (no ask_user_to_check_dm in channel)' do
        payload = params(scope: 'DM')
        template_params_result = { item_name: 'Sample', display_id: 1 }
        context_switch_message = nil
        dm_payload = { dm_payload: true }
        post_message_double = double('PostMessage', call: 'success')
        handler = described_class.new(params: payload)

        # Gchat handler does not guard post_freddy_context_switch_event with dm_scope? (unlike Slack); the event is
        # instantiated but #call typically no-ops when va_summarize / chatgpt path is off.
        allow(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).to receive(:new).with(params: payload).and_return(double(call: nil))
        expect(ServiceBot::VaContextSwitchDataStore).not_to receive(:new)
        expect(ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFillIntent::TemplateParams).to receive(:new)
          .with(params: payload).and_return(double(call: template_params_result))
        expect(ServiceBot::FreddyCallbackHandlers::Gchat::ContextSwitchMessageBuilder).to receive(:new)
          .with(params: payload).and_return(double(call: context_switch_message))
        expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
          hash_including(
            template: :gchat_sr_partial_form_fill,
            template_params: hash_including(context_switch_message: context_switch_message)
          )
        ).and_return(double(dm_payload: dm_payload))
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: dm_payload).and_return(post_message_double)

        handler.call
      end
    end

    context 'when scope is GROUP' do
      # Happy Scenario: dm_thread_support enabled -> no context switch event, set redis, post with reference_id
      it 'sets va scope switch metadata and posts form fill with reference_id when dm_thread_support is enabled' do
        payload = params(scope: 'GROUP', group_id: '1222', channel_thread_id: '122.33334')
        allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
        template_params_result = { item_name: 'Sample' }
        context_builder_double = double('ContextSwitchMessageBuilder', call: 'context message')
        dm_payload = { reference_id: 'ref-123' }
        va_data_store_double = double('VaContextSwitchDataStore', call: nil)
        post_message_double = double('PostMessage', call: 'success')
        handler = described_class.new(params: payload)

        expect(ServiceBot::Actions::PostMessage).to receive(:new).exactly(2).times.and_return(post_message_double)
        expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).not_to receive(:new)
        expect(ServiceBot::VaContextSwitchDataStore).to receive(:new).with(params: payload).and_return(va_data_store_double)
        expect(ServiceBot).to receive(:va_scope_switch_ref_id).with(payload[:conversation_id]).and_return('ref-123')
        expect(ServiceBot::FreddyCallbackHandlers::Gchat::ContextSwitchMessageBuilder).to receive(:new).with(params: payload).and_return(context_builder_double)
        allow(ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFillIntent::TemplateParams).to receive(:new).and_return(double(call: template_params_result))
        mf = double('MessagePayloadFactory')
        allow(mf).to receive(:channel_payload).and_return({})
        allow(mf).to receive(:dm_payload).and_return(dm_payload)
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(mf)

        handler.call
      end

      # Edge Case: dm_thread_support disabled -> ask user to check DM, post context switch event, post form fill to DM
      it 'posts ask_user_to_check_dm in channel and context switch event when dm_thread_support is disabled' do
        payload = params(scope: 'GROUP', group_id: '1222', channel_thread_id: '122.33334')
        allow(Account.current).to receive(:va_summarize_enabled?).and_return(false)
        template_params_result = { item_name: 'Sample' }
        context_switch_event_double = double('FreddyContextSwitchEvent', call: nil)
        dm_payload = { reference_id: nil }
        post_message_double = double('PostMessage', call: 'success')
        handler = described_class.new(params: payload)

        expect(ServiceBot::Actions::PostMessage).to receive(:new).exactly(2).times.and_return(post_message_double)
        expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).to receive(:new).with(params: payload).and_return(context_switch_event_double)
        expect(ServiceBot::VaContextSwitchDataStore).not_to receive(:new)
        allow(ServiceBot).to receive(:va_scope_switch_ref_id).and_return(nil)
        expect(ServiceBot::FreddyCallbackHandlers::Gchat::ContextSwitchMessageBuilder).to receive(:new).with(params: payload).and_return(double(call: 'context message'))
        allow(ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFillIntent::TemplateParams).to receive(:new).and_return(double(call: template_params_result))
        mf = double('MessagePayloadFactory')
        allow(mf).to receive(:channel_payload).and_return({})
        allow(mf).to receive(:dm_payload).and_return(dm_payload)
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(mf)

        handler.call
      end
    end
  end
end
