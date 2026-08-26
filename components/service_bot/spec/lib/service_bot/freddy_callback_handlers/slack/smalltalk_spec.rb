# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::SmalltalkIntent do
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
          message_id: '88fdeced-a6ef-4e5d-8b9f-0d058aa1bef1',
          trace_id: '24851e3d-c6a0-443d-a0c6-5a8939d4befa',
          intent_type: 'smalltalk',
          message_text: 'I understand.'
        }
      ],
      id: 'slack'
    }.with_indifferent_access
  end

  def output_payload
    {
      is_markdown: false,
      body: {
        SLACK: {
          text: 'I understand.',
          blocks: [
            {
              type: 'section',
              text: {
                type: 'mrkdwn',
                text: 'I understand.'
              }
            }
          ]
        }
      },
      realm: 'slack',
      user_email: @agent.email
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
      group_id: '1234'
    }.with_indifferent_access
  end

  def channel_message
    "I understand.\n #{ I18n.t('integrations.slack_template.type_your_query')}"
  end

  # rubocop:enable Style/StringLiterals, Layout/SpaceAroundOperators, Metrics/MethodLength, Style/WordArray

  describe '#call' do
    it 'posts the smalltalk ' do
      # stub
      allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return('success')
      # stub
      smalltalk = ServiceBot::FreddyCallbackHandlers::Slack::SmalltalkIntent.new(params: smalltalk_params)
      expect(smalltalk.call).to eq('success')
    end
  end
end
