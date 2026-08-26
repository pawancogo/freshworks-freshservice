# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::SmalltalkIntent, type: :controller do
  before { @agent.make_current }

  def payload(scope: 'DM')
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

  context 'when scope is DM' do
    it 'calls smalltalk Dm handler' do
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::Smalltalk::Dm).to receive(:call).once
      ServiceBot::FreddyCallbackHandlers::Gchat::SmalltalkIntent.new(params: payload(scope: 'DM')).call
    end
  end

  context 'when scope is GROUP' do
    it 'calls smalltalk Group handler' do
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::Smalltalk::Group).to receive(:call).once
      ServiceBot::FreddyCallbackHandlers::Gchat::SmalltalkIntent.new(params: payload(scope: 'GROUP')).call
    end
  end
end
