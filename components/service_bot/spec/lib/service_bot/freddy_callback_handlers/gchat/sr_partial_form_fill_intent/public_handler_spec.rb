# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFillIntent::PublicHandler, type: :controller do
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
        scope: options[:scope] || 'GROUP',
        group_id: options[:group_id] || '1222',
        channel_thread_id: options[:channel_thread_id] || '122.33334'
      },
      responses: [
        {
          intent_type: 'create_service_request_complex_form',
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
    # Happy Scenario: posts form fill response to channel
    it 'posts form fill response to channel using sr_partial_form_fill template and channel_payload' do
      payload = params(scope: 'GROUP', group_id: '1222', channel_thread_id: '122.33334')
      template_params_result = { item_name: 'Sample', display_id: 1, field_value_map: {} }
      channel_payload = { channel_payload: true }
      post_message_double = double('PostMessage', call: 'success')

      expect(ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFillIntent::TemplateParams).to receive(:new)
        .with(params: payload).and_return(double(call: template_params_result))
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        context: payload[:channel_context],
        template: :gchat_sr_partial_form_fill,
        template_params: template_params_result
      ).and_return(double(channel_payload: channel_payload))
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: channel_payload).and_return(post_message_double)

      described_class.new(params: payload).call
    end
  end
end
