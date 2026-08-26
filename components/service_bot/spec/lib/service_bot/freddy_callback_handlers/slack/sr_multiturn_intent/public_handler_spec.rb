# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::SrMultiturnIntent::PublicHandler do
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def service_request_multiturn_params(options = {})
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
        event_type: 'message_received',
        scope: options[:scope] || 'DM',
        group_id: options[:group_id] || nil,
        channel_thread_id: options[:channel_thread_id] || nil
      },
      responses: [
        {
          'intent_type': 'service_request_multiturn',
          'nlu_intent': 'service_items',
          'intent_meta': {
            'service_item_id': '123',
            'status': 'FORM_FILLING_IN_PROGRESS',
            'fields': [
              {
                'name': 'one_piece',
                'value': 'monkey.d.luffy'
              }
            ]
          },
          message_text: 'I have found these services items from my library. Please select one to proceed.'
        }
      ],
      id: 'slack'
    }.with_indifferent_access
  end

  describe '#call' do
    it 'posts multiturn response to channel' do
      payload = service_request_multiturn_params({ scope: 'GROUP', group_id: '1222', channel_thread_id: '122.33334' })
      expected_payload = { is_markdown: false, body: { 'SLACK' => { 'text' => 'I have found these services items from my library. Please select one to proceed.', 'blocks' => [{ 'type' => 'section', 'text' => { 'type' => 'mrkdwn', 'text' => 'I have found these services items from my library. Please select one to proceed.' } }] } }, realm: 'slack', group_id: "1222", realm_thread_id: "122.33334", realm_workspace_id: 'ABCD1234', reference_id: nil }
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: expected_payload).and_return(double('PostMessage', call: 'success'))
      ServiceBot::FreddyCallbackHandlers::Slack::SrMultiturnIntent::PublicHandler.new(params: payload).call
    end

    context 'when slack_group_streaming is enabled' do
      it 'uses streaming handler to post multiturn response' do
        allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
        payload = service_request_multiturn_params({ scope: 'GROUP', group_id: '1222', channel_thread_id: '122.33334' })
        handler = ServiceBot::FreddyCallbackHandlers::Slack::SrMultiturnIntent::PublicHandler.new(params: payload)
        expect(handler).to receive(:post_or_update_message).with(hash_including(realm: 'slack')).once
        handler.call
      end
    end
  end
end
