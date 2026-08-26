# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::Smalltalk::Group do
  def smalltalk_params(options = {})
    {
      product: 'freshservice',
      advice_callback_url: 'https://surya-2021-sep-23.freshgame.com/answer_bot/freddy/slack/intent',
      account_id: '1',
      group_id: '1000001738',
      query_text: 'test',
      query_text_locale: 'en',
      intent_preferences: {
        smalltalk_enabled: true,
        nlu_enabled: true,
        solution_articles_enabled: true,
        solution_articles_include_private: true,
        solution_articles_size: 10,
        service_items_enabled: true,
        service_items_include_private: true,
        service_items_size: 10,
        static_actions_enabled: true,
        static_action_classes: %w[
          fservice_agent_actions
          fservice_requester_actions
        ],
        canned_responses_enabled: false,
        canned_responses_size: nil,
        include_solution_article_description: true,
        include_service_item_description: true
      },
      conversation_id: 'a14cda08-37e5-488b-8617-ff890519a727',
      message_id: '1632490670.001600',
      channel_type: 'chat',
      channel_product: 'slack',
      channel_context: {
        channel_unique_id: 'ABCD1234',
        user_email: @agent.email,
        channel_id: 7839866231326568286,
        channel_type: 'SLACK',
        account_id: 26663,
        request_id: '39796dd6-a812-4c4d-a284-99f716cd1fd9',
        portal_id: 1000001738,
        recieved_at: 1632490671197,
        fs_request_id: 'ae0c2daf-ce9b-9163-92d0-b8cf2e0806c6',
        user_id: 1000036334,
        event_type: options[:event_type] || 'message_received',
        scope: options[:scope] || 'DM',
        group_id: options[:group_id] || nil,
        channel_thread_id: options[:channel_thread_id] || nil
      },
      responses: [
        {
          message_id: '88fdeced-a6ef-4e5d-8b9f-0d058aa1bef1',
          trace_id: '24851e3d-c6a0-443d-a0c6-5a8939d4befa',
          intent_type: 'smalltalk',
          message_text: 'I understand.'
        }
      ],
      id: 'slack'
    }.with_indifferent_access
  end

  def channel_scope_output_payload
    {
      is_markdown: false,
      body: {
        SLACK: {
          text: channel_message,
          blocks: [
            {
              type: 'section',
              text: {
                type: 'mrkdwn',
                text: channel_message
              }
            }
          ]
        }
      },
      realm: 'slack',
      realm_thread_id: '1234',
      realm_workspace_id: 'ABCD1234',
      group_id: '1234',
      reference_id: nil
    }.with_indifferent_access
  end

  def channel_message
    "I understand.\n #{ I18n.t('integrations.slack_template.type_your_query')}"
  end

  describe '#call' do
    context 'when event is app_mention' do
      it 'posts message to Slack' do
        @agent.make_current
        post_message_double = double('PostMessage', call: 'success')
        expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post_message_double)
        group = ServiceBot::FreddyCallbackHandlers::Slack::Smalltalk::Group.new(params: smalltalk_params(event_type: 'app_mention'))
        group.call
      end
    end

    context 'when event is message_received' do
      it 'skips posting message to slack' do
        @agent.make_current
        expect_any_instance_of(ServiceBot::Actions::PostMessage).not_to receive(:call)
        ServiceBot::FreddyCallbackHandlers::Slack::Smalltalk::Group.new(params: smalltalk_params(event_type: 'message_received')).call
      end
    end

    context 'when slack_group_streaming is enabled' do
      it 'uses streaming handler to post message even on message_received' do
        @agent.make_current
        allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
        allow(Account.current).to receive(:mee_slack_group_streaming?).and_return(true)
        group = ServiceBot::FreddyCallbackHandlers::Slack::Smalltalk::Group.new(params: smalltalk_params(event_type: 'message_received'))
        allow(group).to receive(:post_or_update_message).and_return(true)
        group.call
        expect(group).to have_received(:post_or_update_message).with(hash_including(realm: 'slack')).once
      end

      it 'uses channel_context when building payload for streaming' do
        @agent.make_current
        allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
        allow(Account.current).to receive(:mee_slack_group_streaming?).and_return(true)
        params_with_ref = smalltalk_params(scope: 'GROUP', group_id: '1234', channel_thread_id: '1234', event_type: 'app_mention')
        params_with_ref[:channel_context][:fs_request_id] = 'test-request-id'
        group = ServiceBot::FreddyCallbackHandlers::Slack::Smalltalk::Group.new(params: params_with_ref)
        allow(group).to receive(:post_or_update_message)
        group.call
        expect(group).to have_received(:post_or_update_message).with(hash_including(realm: 'slack')).once
      end
    end
  end

  describe '#message' do
    it 'returns the smalltalk message' do
      smalltalk = ServiceBot::FreddyCallbackHandlers::Slack::Smalltalk::Group.new(params: smalltalk_params(scope: 'GROUP', group_id: '1234', channel_thread_id: '1234', event_type: 'app_mention'))
      expect(smalltalk.send(:smalltalk_payload).with_indifferent_access).to eq(channel_scope_output_payload)
    end
  end
end
