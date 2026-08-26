# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Dm do
  def static_action_params(action: 'greeting_with_educate_user')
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
        static_action_classes: %w[
          fservice_agent_actions
          fservice_requester_actions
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
        scope: 'DM'
      },
      responses: [
        {
          message_id: 'dc8a64ec-61aa-4e52-b6a9-cc9eba9fd93b',
          trace_id: 'abc6786b-f315-45f1-8297-0da8b3b4c52a',
          intent_type: 'static_actions',
          intent_meta: {
            action_class: 'fservice_requester_actions',
            action: action
          }
        }
      ],
      id: 'slack'
    }.with_indifferent_access
  end
  # rubocop:enable Style/StringLiterals, Layout/SpaceAroundOperators, Metrics/MethodLength, Style/WordArray
  describe '#call' do
    it 'posts static message to slack' do
      @agent.make_current
      # stub
      allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return('success')
      # stub
      static_actions = ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Dm.new(params: static_action_params)
      expect(static_actions.call).to eq('success')
    end
  end

  describe '#message_payload' do
    context 'when static action is greeting_with_educate_user' do
      it 'responds with greeting with educate user payload' do
        @agent.make_current
        I18n.locale = 'en'
        static_actions = ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Dm.new(params: static_action_params(action: 'greeting_with_educate_user'))
        expected_output = {
          is_markdown: false,
          body: {
            SLACK: {
              text: I18n.t('answer_bot.slack.greeting_with_educate_user'),
              blocks: [
                {
                  type: 'section',
                  text: {
                    type: 'plain_text',
                    text: I18n.t('answer_bot.slack.greeting_with_educate_user'),
                    emoji: true
                  }
                }
              ]
            }
          },
          realm: 'slack',
          realm_thread_id: nil,
          realm_workspace_id: nil,
          reference_id: nil,
          user_email: @agent.email
        }.with_indifferent_access
        expect(static_actions.send(:message_payload).with_indifferent_access).to eq(expected_output)
      end
    end

    context 'when static action is educate_user' do
      it 'responds with educate user payload' do
        @agent.make_current
        I18n.locale = 'en'
        static_actions = ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Dm.new(params: static_action_params(action: 'educate_user'))
        expected_output = {
          is_markdown: false,
          body: {
            SLACK: {
              text: I18n.t('answer_bot.slack.educate_user', user_name: @agent.name),
              blocks: [
                {
                  type: 'section',
                  text: {
                    type: 'mrkdwn',
                    text: I18n.t('answer_bot.slack.educate_user', user_name: @agent.name)
                  }
                }
              ]
            }
          },
          realm: 'slack',
          realm_thread_id: nil,
          realm_workspace_id: nil,
          reference_id: nil,
          user_email: @agent.email
        }.with_indifferent_access
        @agent.make_current
        expect(static_actions.send(:message_payload).with_indifferent_access).to eq(expected_output)
      end
    end

    context 'when static action is report_incident' do
      it 'responds with report incident payload' do
        I18n.locale = 'en'
        static_actions = ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Dm.new(params: static_action_params(action: 'report_incident'))
        expected_output = {
          is_markdown: false,
          body: {
            SLACK: {
              text: I18n.t('answer_bot.report_incident_default'),
              blocks: [
                {
                  type: 'section',
                  text: {
                    type: 'mrkdwn',
                    text: I18n.t('answer_bot.report_incident_default')
                  }
                },
                {
                  type: 'actions',
                  elements: [
                    {
                      type: 'button',
                      text: {
                        type: 'plain_text',
                        text: I18n.t('integrations.slack_template.raise_a_ticket'),
                        emoji: true
                      },
                      value: '{"trace_id":"1632470545.006900","is_helpful":true,"query_text":"hi","channel_unique_id":null}',
                      action_id: 'FS_SERVICE_BOT_RAISE_A_TICKET_IN_DM'
                    }
                  ]
                }
              ]
            }
          },
          realm: 'slack',
          realm_thread_id: nil,
          realm_workspace_id: nil,
          reference_id: nil,
          user_email: @agent.email
        }.with_indifferent_access
        @agent.make_current
        payload = static_actions.send(:message_payload).with_indifferent_access
        value = payload['body']['SLACK']['blocks'].dig(1, 'elements', 0, 'value')
        parsed_value = JSON.parse(value).except('conversation_id')
        payload['body']['SLACK']['blocks'].dig(1, 'elements', 0)['value'] = parsed_value.to_json
        expect(payload).to eq(expected_output)
      end
    end

    context 'when static action is report_incident' do
      it 'pre fills the ticket form in the modal' do
        I18n.locale = 'en'
        static_actions = ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Dm.new(params: static_action_params(action: 'report_incident'))
        expected_output = {
          is_markdown: false,
          body: { SLACK: { text: I18n.t('answer_bot.report_incident_default'), blocks: [{ type: 'section', text: { type: 'mrkdwn', text: I18n.t('answer_bot.report_incident_default') } }, { type: 'actions', elements: [{ type: 'button', text: { type: 'plain_text', text: I18n.t('integrations.slack_template.raise_a_ticket'), emoji: true }, value: '{"trace_id":"1632470545.006900","is_helpful":true,"query_text":"hi","channel_unique_id":null}', action_id: 'FS_SERVICE_BOT_RAISE_A_TICKET_IN_DM' }] }] } },
          realm: 'slack',
          realm_thread_id: nil,
          realm_workspace_id: nil,
          reference_id: nil,
          user_email: @agent.email
        }.with_indifferent_access
        @agent.make_current
        payload = static_actions.send(:message_payload).with_indifferent_access
        value = payload['body']['SLACK']['blocks'].dig(1, 'elements', 0, 'value')
        parsed_value = JSON.parse(value).except('conversation_id')
        payload['body']['SLACK']['blocks'].dig(1, 'elements', 0)['value'] = parsed_value.to_json
        expect(payload).to eq(expected_output)
      end
    end

    it 'calls post_or_update_message if mee_slack_streaming is enabled' do
      @agent.make_current
      allow(Account.current).to receive(:mee_slack_streaming?).and_return(true)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Payload).to receive(:post_or_update_message).and_return('streaming success')
      obj = ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Dm.new(
        params: static_action_params(action: 'report_incident')
      )
      expect(obj.call).to eq('streaming success')
    end
  end
end
