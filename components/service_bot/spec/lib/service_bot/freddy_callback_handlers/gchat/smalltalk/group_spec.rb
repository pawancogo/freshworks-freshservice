# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::Smalltalk::Group, type: :controller do
  before { @agent.make_current }

  def payload(scope: 'GROUP')
    {
      product: 'freshservice',
      advice_callback_url: 'https://localhost.freshservice.com/answer_bot/freddy/intent',
      account_id: '1',
      group_id: '27000006048',
      query_text: 'hello',
      query_text_locale: 'en',
      conversation_id: '6456360425811625604',
      message_id: '7345442e-4e4c-4f51-84bc-7826180bc3ca',
      channel_type: 'chat',
      channel_product: 'gchat',
      channel_context: {
        user_email: 'sample@freshservice.com',
        channel_unique_id: 'gchat-workspace-123',
        channel_type: 'GCHAT',
        account_id: '1',
        request_id: 'req-123',
        portal_id: '27000006048',
        fs_request_id: '6295a1ec-6cde-9dd3-9c42-23c652748dd0',
        user_id: 100,
        event_type: 'message_received',
        scope: scope,
        group_id: (scope == 'GROUP') ? '1000001738' : nil,
        channel_thread_id: (scope == 'GROUP') ? '1234' : nil
      },
      responses: [
        {
          message_id: '88fdeced-a6ef-4e5d-8b9f-0d058aa1bef1',
          trace_id: '24851e3d-c6a0-443d-a0c6-5a8939d4befa',
          intent_type: 'smalltalk',
          message_text: 'I understand.'
        }
      ],
      id: 'gchat'
    }.with_indifferent_access
  end

  describe '#call' do
    it 'posts smalltalk message via PostMessage with channel_payload' do
      post_message_double = instance_double(ServiceBot::Actions::PostMessage, call: 'success')
      allow(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(post_message_double)

      group = described_class.new(params: payload(scope: 'GROUP'))
      expect(group.call).to eq('success')

      expect(ServiceBot::Actions::PostMessage).to have_received(:new) do |args|
        expect(args[:payload]).to include(
          realm: 'gchat',
          group_id: '1000001738'
        )
        expect(args[:payload]).to have_key(:realm_thread_id)
      end
    end

    it 'builds payload with simple_message template and message from responses' do
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: 'success'))
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_call_original

      group = described_class.new(params: payload(scope: 'GROUP'))
      group.call

      expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
        context: hash_including(scope: 'GROUP', group_id: '1000001738'),
        template: :gchat_simple_message,
        template_params: { message: 'I understand.' }
      )
    end
  end
end
