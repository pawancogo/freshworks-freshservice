# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::SrReviewIntent::PrivateHandler, type: :controller do
  include Catalog::ItemHelper

  before do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def create_catalog_item_with_custom_fields
    category = create_service_category
    new_item = create_service_item(category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
    item_fields = [:custom_text, :custom_dropdown].map { |type| get_field({ type: type }) }
    new_item.fields = item_fields
    new_item.save
    new_item
  end

  def params(options = {})
    {
      conversation_id: 'a14cda08-37e5-488b-8617-ff890519a727',
      channel_context: {
        user_email: @agent.email,
        account_id: 26663,
        request_id: '39796dd6-a812-4c4d-a284-99f716cd1fd9',
        portal_id: 1000001738,
        scope: options[:scope] || 'DM',
        channel_type: 'GCHAT',
        channel_id: 7839866231326568286,
        event_type: 'message_received',
        markdown_text: 'I have printer issues'
      },
      responses: [{
        intent_type: 'review_service_request',
        nlu_intent: 'service_items',
        intent_meta: {
          service_item_id: options[:item]&.id,
          status: :INVALID,
          fields: [
            { name: 'employee_first_name', value: 'Surya' },
            { name: 'employee_last_name', value: 'G' }
          ]
        }
      }],
      id: 'gchat'
    }.with_indifferent_access
  end

  describe '#call' do
    before do
      allow(ServiceBot::ViewHelper).to receive(:random_description).and_return('Review message')
    end

    context 'when scope is DM' do
      it 'posts sr_review to DM only (no ask_user_to_check_dm, no context switch event, no redis)' do
        item = create_catalog_item_with_custom_fields
        payload = params(scope: 'DM', item: item)
        dm_payload = { dm_payload: true }
        post_message_double = double('PostMessage', call: 'success')

        allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: payload).and_return(
          double('Validator', valid?: true, valid_label_field_values: [])
        )
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: dm_payload).and_return(post_message_double)
        expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
          hash_including(
            template: :gchat_sr_review,
            context: hash_including(reference_id: nil)
          )
        ).and_return(double(dm_payload: dm_payload))
        allow(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).to receive(:new).and_return(double('FreddyContextSwitchEvent', call: nil))
        expect(ServiceBot::VaContextSwitchDataStore).not_to receive(:new)

        described_class.new(params: payload).call
      end
    end

    context 'when scope is GROUP' do
      context 'when dm_thread_support (va_summarize_enabled) is disabled' do
        it 'posts ask_user_to_check_dm in channel, context switch event, then sr_review to DM with reference_id nil' do
          item = create_catalog_item_with_custom_fields
          payload = params(scope: 'GROUP', item: item)
          allow(Account.current).to receive(:va_summarize_enabled?).and_return(false)
          allow(ServiceBot).to receive(:va_scope_switch_ref_id).and_return(nil)
          channel_payload = { channel_payload: true }
          dm_payload = { dm_payload: true, reference_id: nil }
          post_message_double = double('PostMessage', call: 'success')
          context_switch_event_double = double('FreddyContextSwitchEvent', call: nil)

          allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: payload).and_return(
            double('Validator', valid?: true, valid_label_field_values: [])
          )
          expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: channel_payload).and_return(post_message_double)
          expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: dm_payload).and_return(post_message_double)
          expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
            context: payload[:channel_context],
            template: :gchat_simple_message,
            template_params: hash_including(:message)
          ).and_return(double(channel_payload: channel_payload))
          expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
            hash_including(template: :gchat_sr_review, context: hash_including(reference_id: nil))
          ).and_return(double(dm_payload: dm_payload))
          expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).to receive(:new).with(params: payload).and_return(context_switch_event_double)
          expect(ServiceBot::VaContextSwitchDataStore).not_to receive(:new)

          described_class.new(params: payload).call
        end
      end

      context 'when dm_thread_support (va_summarize_enabled) is enabled' do
        it 'posts ask_user_to_check_dm, sets va metadata in redis, posts sr_review with reference_id (no context switch event)' do
          item = create_catalog_item_with_custom_fields
          payload = params(scope: 'GROUP', item: item)
          allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
          channel_payload = { channel_payload: true }
          dm_payload = { reference_id: 'ref-123' }
          post_message_double = double('PostMessage', call: 'success')
          va_data_store_double = double('VaContextSwitchDataStore', call: nil)

          allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: payload).and_return(
            double('Validator', valid?: true, valid_label_field_values: [])
          )
          allow(ServiceBot).to receive(:va_scope_switch_ref_id).with(payload[:conversation_id]).and_return('ref-123')
          expect(ServiceBot::Actions::PostMessage).to receive(:new).exactly(2).times.and_return(post_message_double)
          expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
            context: payload[:channel_context],
            template: :gchat_simple_message,
            template_params: hash_including(:message)
          ).and_return(double(channel_payload: channel_payload))
          expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
            hash_including(context: hash_including(reference_id: 'ref-123'), template: :gchat_sr_review)
          ).and_return(double(dm_payload: dm_payload))
          expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).not_to receive(:new)
          expect(ServiceBot::VaContextSwitchDataStore).to receive(:new).with(params: payload).and_return(va_data_store_double)

          described_class.new(params: payload).call
        end
      end
    end

    describe 'check_dm_message' do
      context 'when scope is GROUP (conversational_support_enabled?)' do
        it 'loads conversational_sr_dm_message for the in-channel "check DM" nudge' do
          item = create_catalog_item_with_custom_fields
          payload = params(scope: 'GROUP', item: item)
          allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).and_return(double('Validator', valid?: true, valid_label_field_values: []))
          allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
          allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(double(channel_payload: {}, dm_payload: {}))
          allow(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).to receive(:new).and_return(double('FreddyContextSwitchEvent', call: nil))

          expect(I18n).to receive(:t).with('answer_bot.templates.conversational_sr_dm_message').and_return('Check DM for details')
          expect(I18n).not_to receive(:t).with('answer_bot.templates.access_control_check_dm_msg')
          expect(I18n).not_to receive(:t).with('answer_bot.templates.check_dm')

          described_class.new(params: payload).call
        end
      end
    end

    context 'streaming with cached stream_id (group-scope context switch)' do
      it 'PUT-updates the in-channel typing card with the "check DM" copy, clears the stream_id, and POSTs the SR review fresh to the DM' do
        item = create_catalog_item_with_custom_fields
        payload = params(scope: 'GROUP', item: item)
        cached_stream_id = 'spaces/AAQA7i3l0LY/messages/DpxD7j_UuEc.4MtoxW4vzkU'
        channel_payload = { channel_payload: true }
        dm_payload = { dm_payload: true, reference_id: nil }
        update_message_double = double('UpdateMessage', call: 'success')
        post_message_double = double('PostMessage', call: 'success')

        allow(Account.current).to receive(:va_summarize_enabled?).and_return(false)
        allow(ServiceBot).to receive(:va_scope_switch_ref_id).and_return(nil)
        allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: payload).and_return(
          double('Validator', valid?: true, valid_label_field_values: [])
        )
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
          hash_including(template: :gchat_sr_review)
        ).and_return(double(dm_payload: dm_payload))
        allow(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).to receive(:new).and_return(double('FreddyContextSwitchEvent', call: nil))

        described_class.new(params: payload).call
      end
    end
  end
end
