# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesMultiturn do
  def params
    {
      "product": "freshservice",
      "advice_callback_url": "https://surya-2021-sep-23.freshgame.com/answer_bot/freddy/slack/intent",
      "account_id": "1",
      "group_id": "1000001738",
      "query_text": "test",
      "query_text_locale": "en",
      "intent_preferences": {
          "smalltalk_enabled": true,
          "nlu_enabled": true,
          "solution_articles_enabled": true,
          "solution_articles_include_private": true,
          "solution_articles_size": 10,
          "service_items_enabled": true,
          "service_items_include_private": true,
          "service_items_size": 10,
          "static_actions_enabled": true,
          "static_action_classes": %w[
              fservice_agent_actions
              fservice_requester_actions
          ],
          "canned_responses_enabled": false,
          "canned_responses_size": nil,
          "include_solution_article_description": true,
          "include_service_item_description": true
      },
      "conversation_id": "a14cda08-37e5-488b-8617-ff890519a727",
      "message_id": "1632490670.001600",
      "channel_type": "chat",
      "channel_product": "slack",
      "channel_context": {
          "user_email": "gnanasuriyan.gnanaoli@freshworks.com",
          "channel_id": 7839866231326568286,
          "channel_type": "SLACK",
          "account_id": 26663,
          "request_id": "39796dd6-a812-4c4d-a284-99f716cd1fd9",
          "portal_id": 1000001738,
          "recieved_at": 1632490671197,
          "fs_request_id": "ae0c2daf-ce9b-9163-92d0-b8cf2e0806c6",
          "user_id": 1000036334,
          "event_type": "message_received",
          "scope": "DM"
      },
      "responses": [
          {
              "message_id": "145f6064-25f4-46ed-853b-a3f5f754e790",
              "trace_id": "114e1524-67ef-4113-a2a4-a12996580948",
              "intent_type": "solution_articles_multiturn",
              "intent_meta": {
                  "articles": [],
                  "summarized_content": "To check VPN client settings, follow these steps:\n\n1. Open the VPN client software on your device.\n2. Look for the settings or configuration option in the menu or toolbar.\n3. Click on the settings or configuration option.\n4. Check the settings for the VPN client, such as the VPN server address, protocol, authentication method, and any other settings that may be relevant.\n5. Make any necessary changes to the settings and save them.\n\nIf you're unsure about any of the settings, you can consult the VPN provider's documentation or contact their customer support for assistance."
              },
              "keyword_query": "check vpn client settings",
              "nlu_intent": "solution_articles"
          }
      ],
      "id": "slack"
    }.with_indifferent_access
  end

  describe '#call' do
    it 'sends simple message with summarized content' do
      expected_payload = {
        is_markdown: false,
        body: {
          "SLACK" => {
            "text" => "To check VPN client settings, follow these steps:\n\n1. Open the VPN client software on your device.\n2. Look for the settings or configuration option in the menu or toolbar.\n3. Click on the settings or configuration option.\n4. Check the settings for the VPN client, such as the VPN server address, protocol, authentication method, and any other settings that may be relevant.\n5. Make any necessary changes to the settings and save them.\n\nIf you're unsure about any of the settings, you can consult the VPN provider's documentation or contact their customer support for assistance.",
            "blocks" => [
              {
                "type" => "section",
                "text" => {
                  "type" => "mrkdwn",
                  "text" => "To check VPN client settings, follow these steps:\n\n1. Open the VPN client software on your device.\n2. Look for the settings or configuration option in the menu or toolbar.\n3. Click on the settings or configuration option.\n4. Check the settings for the VPN client, such as the VPN server address, protocol, authentication method, and any other settings that may be relevant.\n5. Make any necessary changes to the settings and save them.\n\nIf you're unsure about any of the settings, you can consult the VPN provider's documentation or contact their customer support for assistance."
                }
              }
            ]
          }
        },
        realm: "slack",
        realm_thread_id: nil,
        realm_workspace_id: nil,
        reference_id: nil,
        user_email: "gnanasuriyan.gnanaoli@freshworks.com"
      }
      allow(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: expected_payload).and_return(double('PostMessage', call: 'success'))
      expect(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesMultiturn.new(params: params).call).to eq('success')
    end
  end

  it 'calls post_or_update_message if mee_slack_streaming is enabled' do
    @agent.make_current
    allow(Account.current).to receive(:mee_slack_streaming?).and_return(true)
    allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesMultiturn).to receive(:post_or_update_message).and_return('streaming success')
    proxy_obj = ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesMultiturn.new(params: params)
    expect(proxy_obj.call).to eq('streaming success')
  end
end
