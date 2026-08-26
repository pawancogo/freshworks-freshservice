# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::StaticActionsIntent do
  # rubocop:disable Style/WordArray
  def static_action_params(scope: 'DM')
    {
      product: 'freshservice',
      advice_callback_url: 'https://surya-2021-sep-23.freshgame.com/answer_bot/freddy/slack/intent',
      account_id: '1',
      group_id: '1000001738',
      query_text: 'hi',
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
        static_action_classes: [
          'fservice_agent_actions',
          'fservice_requester_actions'
        ],
        canned_responses_enabled: false,
        canned_responses_size: nil,
        include_solution_article_description: true,
        include_service_item_description: true
      },
      conversation_id: '26c98a58-7988-4c92-bd7f-8e13148bc52f',
      message_id: '1632470545.006900',
      channel_type: 'chat',
      channel_product: 'slack',
      channel_context: {
        user_email: @agent.email,
        channel_id: 7839866231326568286,
        channel_type: 'SLACK',
        account_id: 26663,
        request_id: '44639554-3721-4b84-9435-857fe5f4e70f',
        portal_id: 1000001738,
        recieved_at: 1632470545921,
        fs_request_id: '8f657d49-1823-40e1-9e35-dadd60296e00',
        user_id: 1000036334,
        event_type: 'message_received',
        scope: scope
      },
      responses: [
        {
          message_id: 'dc8a64ec-61aa-4e52-b6a9-cc9eba9fd93b',
          trace_id: 'abc6786b-f315-45f1-8297-0da8b3b4c52a',
          intent_type: 'static_actions',
          intent_meta: {
            action_class: 'fservice_requester_actions',
            action: 'greeting_with_educate_user'
          }
        }
      ],
      id: 'slack'
    }
  end
  # rubocop:enable Style/StringLiterals, Layout/SpaceAroundOperators, Metrics/MethodLength, Style/WordArray

  describe '#call' do
    context 'when scope is DM' do
      it 'calls Dm handler' do
        # stub
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Dm).to receive(:call).and_return('success')
        # stub
        static_actions = ServiceBot::FreddyCallbackHandlers::Slack::StaticActionsIntent.new(params: static_action_params)
        expect(static_actions.call).to eq('success')
      end
    end

    context 'when scope is GROUP' do
      it 'calls Group handler' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group).to receive(:call).and_return('success')
        static_actions = ServiceBot::FreddyCallbackHandlers::Slack::StaticActionsIntent.new(params: static_action_params(scope: 'GROUP'))
        expect(static_actions.call).to eq('success')
      end
    end
  end
end
