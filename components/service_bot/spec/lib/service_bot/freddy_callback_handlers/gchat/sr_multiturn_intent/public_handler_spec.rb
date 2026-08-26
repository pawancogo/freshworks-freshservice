# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::SrMultiturnIntent::PublicHandler, type: :controller do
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
        channel_unique_id: 'gchat-space-123',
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
        scope: options[:scope] || 'GROUP',
        group_id: options[:group_id] || '1222',
        channel_thread_id: options[:channel_thread_id] || '122.33334'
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
    it 'posts multiturn response to channel using simple_message template and channel_payload' do
      payload = service_request_multiturn_params(scope: 'GROUP', group_id: '1222', channel_thread_id: '122.33334')
      post_message_double = double('PostMessage', call: 'success')

      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        context: payload[:channel_context],
        template: :gchat_simple_message,
        template_params: { message: 'I have found these services items from my library. Please select one to proceed.' }
      ).and_return(double(channel_payload: { channel_payload: true }))

      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { channel_payload: true }).and_return(post_message_double)

      described_class.new(params: payload).call
    end

    it 'passes message_text from first response to MessagePayloadFactory' do
      payload = service_request_multiturn_params
      payload[:responses].first[:message_text] = 'Custom message text'

      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        context: payload[:channel_context],
        template: :gchat_simple_message,
        template_params: { message: 'Custom message text' }
      ).and_return(double(channel_payload: {}))
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: {}).and_return(double(call: 'success'))

      described_class.new(params: payload).call
    end
  end
end
