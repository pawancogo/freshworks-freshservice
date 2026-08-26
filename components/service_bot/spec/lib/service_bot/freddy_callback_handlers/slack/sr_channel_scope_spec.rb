# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::SrChannelScope, type: :unit do
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def sr_channel_scope_params(options = {})
    {
      product: 'freshservice',
      advice_callback_url: 'https://test.freshgame.com/answer_bot/freddy/slack/intent',
      account_id: Account.current.id,
      query_text: 'test query',
      query_text_locale: 'en',
      conversation_id: 'test-conversation-id',
      message_id: '1632490670.001600',
      channel_type: 'chat',
      channel_product: 'slack',
      channel_context: {
        channel_unique_id: 'ABCD1234',
        user_email: @agent.email,
        channel_id: 7839866231326568286,
        channel_type: 'SLACK',
        account_id: Account.current.id,
        request_id: 'test-request-id',
        portal_id: 1000001738,
        fs_request_id: 'test-fs-request-id',
        user_id: 1000036334,
        event_type: 'message_received',
        scope: options[:scope] || 'GROUP',
        group_id: options[:group_id] || '1234',
        channel_thread_id: options[:channel_thread_id] || '1234'
      },
      responses: [
        {
          intent_type: 'create_service_request',
          message_text: 'Test message'
        }
      ],
      id: 'slack'
    }.with_indifferent_access
  end

  describe '#call' do
    context 'when conversational_support_in_slack_channel is enabled and scope is GROUP' do
      it 'posts ask user to check dm message' do
        allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        handler = ServiceBot::FreddyCallbackHandlers::Slack::SrChannelScope.new(
          params: sr_channel_scope_params(scope: 'GROUP', group_id: '1234', channel_thread_id: '1234')
        )
        handler.call
      end
    end

    context 'when scope is DM' do
      it 'does not post message' do
        allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
        expect_any_instance_of(ServiceBot::Actions::PostMessage).not_to receive(:call)
        handler = ServiceBot::FreddyCallbackHandlers::Slack::SrChannelScope.new(
          params: sr_channel_scope_params(scope: 'DM')
        )
        handler.call
      end
    end

    context 'when conversational_support_in_slack_channel is disabled' do
      it 'does not post message' do
        allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(false)
        expect_any_instance_of(ServiceBot::Actions::PostMessage).not_to receive(:call)
        handler = ServiceBot::FreddyCallbackHandlers::Slack::SrChannelScope.new(
          params: sr_channel_scope_params(scope: 'GROUP')
        )
        handler.call
      end
    end

    context 'when slack_group_streaming is enabled' do
      it 'uses streaming handler to post message' do
        allow(Account.current).to receive(:conversational_support_in_slack_channel?).and_return(true)
        allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
        handler = ServiceBot::FreddyCallbackHandlers::Slack::SrChannelScope.new(
          params: sr_channel_scope_params(scope: 'GROUP', group_id: '1234', channel_thread_id: '1234')
        )
        expect(handler).to receive(:post_or_update_message).with(hash_including(realm: 'slack')).once
        handler.call
      end
    end
  end
end
