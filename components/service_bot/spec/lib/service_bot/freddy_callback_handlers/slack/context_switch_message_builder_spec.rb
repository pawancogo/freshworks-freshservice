# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::ContextSwitchMessageBuilder do
  before_all do
    Account.current.main_portal_from_cache.make_current
  end

  def params(options = {})
    {
      product: 'freshservice',
      advice_callback_url: 'https://surya-2021-sep-23.freshgame.com/answer_bot/freddy/slack/intent',
      account_id: '1',
      group_id: '1000001738',
      query_text: options[:query_text],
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
          "intent_type": "service_request_multiturn",
          "nlu_intent": "service_items",
          "intent_meta": {
            "service_item_id": "123",
            "fields": [
              {
                "name": "one_piece",
                "value": "monkey.d.luffy"
              }
            ]
          },
          message_text: 'I have found these services items from my library. Please select one to proceed.'
        }
      ],
      id: 'slack'
    }.with_indifferent_access
  end

  context 'when conversational_support_in_channel is disabled' do
    it 'context switch message is returned nil' do
      allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(false)
      expect(ServiceBot::FreddyCallbackHandlers::Slack::ContextSwitchMessageBuilder.new(params: params({ scope: 'GROUP', query_text: 'test' })).call).to be nil
    end
  end

  context 'when conversational_support_in_channel is enabled' do
    context 'when slack groups API returns empty response' do
      it 'return context switch message with default channel name' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
        allow(ServiceBot::Actions::SlackGroups).to receive(:new).and_return(double('SlackGroups', call: nil))
        expect(ServiceBot::FreddyCallbackHandlers::Slack::ContextSwitchMessageBuilder.new(params: params({ scope: 'GROUP', query_text: 'test' })).call).to eq('@sample, continuing the conversation from *channel* about this: *test*')
      end
    end

    context 'when group id is not present in slack group API response' do
      it 'return context switch message with default channel name' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
        allow(ServiceBot::Actions::SlackGroups).to receive(:new).and_return(double('SlackGroups', call: slack_group_channels_response))
        expect(ServiceBot::FreddyCallbackHandlers::Slack::ContextSwitchMessageBuilder.new(params: params({ scope: 'GROUP', group_id: '1234', query_text: 'test' })).call).to eq('@sample, continuing the conversation from *channel* about this: *test*')
      end
    end

    context 'when group id is present in slack group API response' do
      it 'return context switch message with channel name' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
        allow(ServiceBot::Actions::SlackGroups).to receive(:new).and_return(double('SlackGroups', call: slack_group_channels_response))
        expect(ServiceBot::FreddyCallbackHandlers::Slack::ContextSwitchMessageBuilder.new(params: params({ scope: 'GROUP', group_id: '12345', query_text: 'test' })).call).to eq('@sample, continuing the conversation from *general channel* about this: *test*')
      end
    end
  end

  context 'when query_text is absent but channel_context has markdown_text (A3 / Agent Studio)' do
    it 'uses markdown_text for the truncated query snippet' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
      allow(ServiceBot::Actions::SlackGroups).to receive(:new).and_return(double('SlackGroups', call: slack_group_channels_response))
      merged = params({ scope: 'GROUP', group_id: '12345', query_text: nil })
      merged[:channel_context][:markdown_text] = 'place request'

      expect(
        ServiceBot::FreddyCallbackHandlers::Slack::ContextSwitchMessageBuilder.new(params: merged).call
      ).to eq('@sample, continuing the conversation from *general channel* about this: *place request*')
    end
  end

  context 'when query text is more than 50 characters' do
    it 'truncates query text to 50 characters' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
      allow(ServiceBot::Actions::SlackGroups).to receive(:new).and_return(double('SlackGroups', call: slack_group_channels_response))
      context_switch_message_builder = ServiceBot::FreddyCallbackHandlers::Slack::ContextSwitchMessageBuilder.new(params: params({ scope: 'GROUP', query_text: Faker::Lorem.characters(number: 60) }))
      expect(context_switch_message_builder.send(:query_text).length).to eq(50)
    end
  end

  describe '#query_text' do
    it 'uses the hash as-is when it does not respond to with_indifferent_access' do
      h = { query_text: 'plain-hash-query' }
      allow(h).to receive(:respond_to?).and_wrap_original do |orig, name, *args|
        (name == :with_indifferent_access) ? false : orig.call(name, *args)
      end
      b = ServiceBot::FreddyCallbackHandlers::Slack::ContextSwitchMessageBuilder.new(params: h)
      expect(b.send(:query_text)).to eq('plain-hash-query')
    end
  end

  def slack_group_channels_response
    [
      {
        "id": "12345",
        "realm_channel_id": "C02EZEH4EP9",
        "realm_channel_name": "general channel",
        "type": "PUBLIC",
        "is_archived": false
      }.with_indifferent_access
    ]
  end
end
