# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::SrMultiturnIntent::PrivateHandler do
  before { @agent.make_current }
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
    context 'when scope is GROUP' do
      it 'posts multiturn message with context switch message to DM and calls context switch event class' do
        payload = service_request_multiturn_params({ scope: 'GROUP', group_id: '1222', channel_thread_id: '122.33334' })
        expected_payload = { is_markdown: false, body: { 'SLACK' => { 'text' => 'I have found these services items from my library. Please select one to proceed.', 'blocks' => [{ 'type' => 'section', 'text' => { 'type' => 'mrkdwn', 'text' => 'success' } }, { 'type' => 'section', 'text' => { 'type' => 'mrkdwn', 'text' => 'I have found these services items from my library. Please select one to proceed.' } }] } }, realm: 'slack', realm_thread_id: nil, realm_workspace_id: nil, reference_id: nil, user_email: 'sample@freshservice.com' }
        expect(ServiceBot::FreddyCallbackHandlers::Slack::SrChannelScope).to receive(:new).with(params: payload).and_return(double('SrChannelScope', call: {}))
        expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).to receive(:new).with(params: payload).and_return(double('FreddyContextSwitchEvent', call: 'success'))
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: expected_payload).and_return(double('PostMessage', call: 'success'))
        expect(ServiceBot::FreddyCallbackHandlers::Slack::ContextSwitchMessageBuilder).to receive(:new).with(params: payload).and_return(double('ContextSwitchMessageBuilder', call: 'success'))
        ServiceBot::FreddyCallbackHandlers::Slack::SrMultiturnIntent::PrivateHandler.new(params: payload).call
      end
    end

    context 'when scope is DM' do
      it 'posts multiturn response to DM' do
        payload = service_request_multiturn_params({ scope: 'DM' })
        expected_payload = { is_markdown: false, body: { 'SLACK' => { 'text' => 'I have found these services items from my library. Please select one to proceed.', 'blocks' => [{ 'type' => 'section', 'text' => { 'type' => 'mrkdwn', 'text' => 'I have found these services items from my library. Please select one to proceed.' } }] } }, realm: 'slack', realm_thread_id: nil, realm_workspace_id: nil, reference_id: nil, user_email: 'sample@freshservice.com' }
        expect(ServiceBot::FreddyCallbackHandlers::Slack::SrChannelScope).to receive(:new).with(params: payload).and_return(double('SrChannelScope', call: nil))
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: expected_payload).and_return(double('PostMessage', call: 'success'))
        expect(ServiceBot::FreddyCallbackHandlers::Slack::ContextSwitchMessageBuilder).to receive(:new).with(params: payload).and_return(double('ContextSwitchMessageBuilder', call: nil))
        ServiceBot::FreddyCallbackHandlers::Slack::SrMultiturnIntent::PrivateHandler.new(params: payload).call
      end

      it 'skips calling sr channel scope, context switch event and context switch message builder classes' do
        payload = service_request_multiturn_params({ scope: 'DM' })
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('PostMessage', call: 'success'))
        expect(ServiceBot::FreddyCallbackHandlers::Slack::SrChannelScope).to receive(:new).with(params: payload).and_return(double('ContextSwitchMessageBuilder', call: nil))
        expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).to receive(:new).with(params: payload).never
        expect(ServiceBot::FreddyCallbackHandlers::Slack::ContextSwitchMessageBuilder).to receive(:new).with(params: payload).and_return(double('ContextSwitchMessageBuilder', call: nil))
        ServiceBot::FreddyCallbackHandlers::Slack::SrMultiturnIntent::PrivateHandler.new(params: payload).call
      end
    end

    context 'when slack_dm_thread_support_enabled is enabled' do
      context 'when scope is GROUP' do
        it 'skips posting context switch event' do
          payload = service_request_multiturn_params({ scope: 'GROUP', group_id: '1222', channel_thread_id: '122.33334' })
          allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
          expect(SidekiqWorker).not_to receive(:enqueue).with(ServiceBot::FreddyContextSwitchWorker, any_args)
          expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('FreshconnectProxy', call: {}))
          expect(ServiceBot::FreddyCallbackHandlers::Slack::SrChannelScope).to receive(:new).with(params: payload).and_return(double('SrChannelScope', call: {}))
          ServiceBot::FreddyCallbackHandlers::Slack::SrMultiturnIntent::PrivateHandler.new(params: payload).call
        end
      end

      context 'when scope is DM' do
        it 'skips posting context switch event' do
          payload = service_request_multiturn_params({ scope: 'DM', group_id: '1222', channel_thread_id: '122.33334' })
          allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
          expect(SidekiqWorker).not_to receive(:enqueue).with(ServiceBot::FreddyContextSwitchWorker, any_args)
          expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('FreshconnectProxy', call: {}))
          expect(ServiceBot::FreddyCallbackHandlers::Slack::SrChannelScope).to receive(:new).with(params: payload).and_return(double('SrChannelScope', call: {}))
          ServiceBot::FreddyCallbackHandlers::Slack::SrMultiturnIntent::PrivateHandler.new(params: payload).call
        end
      end
    end

    context 'when slack_dm_thread_support_enabled is not enabled' do
      context 'when scope is GROUP' do
        it 'posts context switch event for GROUP scope' do
          payload = service_request_multiturn_params({ scope: 'GROUP', group_id: '1222', channel_thread_id: '122.33334' })
          allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(false)
          allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
          allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
          expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::FreddyContextSwitchWorker, any_args)
          expect(ServiceBot::FreddyCallbackHandlers::Slack::ContextSwitchMessageBuilder).to receive(:new).with(params: payload).and_return(double('ContextSwitchMessageBuilder', call: nil))
          expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('FreshconnectProxy', call: {}))
          expect(ServiceBot::FreddyCallbackHandlers::Slack::SrChannelScope).to receive(:new).with(params: payload).and_return(double('ContextSwitchMessageBuilder', call: nil))
          ServiceBot::FreddyCallbackHandlers::Slack::SrMultiturnIntent::PrivateHandler.new(params: payload).call
        end
      end
    end
  end

  describe '#post_multiturn_response' do
    it 'calls post_or_update_message if mee_slack_streaming is enabled' do
      @agent.make_current
      allow(Account.current).to receive(:mee_slack_streaming?).and_return(true)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::SrMultiturnIntent::PrivateHandler).to receive(:post_or_update_message).and_return('streaming success')
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::SrMultiturnIntent::PrivateHandler.new(
        params: service_request_multiturn_params({ scope: 'DM', group_id: '1222', channel_thread_id: '122.33334' })
      )
      expect(private_handler.call).to eq('streaming success')
    end
  end
end
