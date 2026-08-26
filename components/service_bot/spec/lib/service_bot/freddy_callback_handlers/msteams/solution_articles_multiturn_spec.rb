# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticlesMultiturn do
  def params
    {
      "product": "freshservice",
      "advice_callback_url": "https://suryabot-jul-12.freshmrr.com/answer_bot/freddy/intent",
      "account_id": "1",
      "group_id": "788",
      "query_text": "need adobe",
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
          "static_action_classes": [
              "fservice_requester_actions"
          ],
          "canned_responses_enabled": false,
          "canned_responses_size": nil,
          "include_solution_article_description": true,
          "include_service_item_description": true
      },
      "conversation_id": "7839866231326573356",
      "message_id": "007ff13c-b2c4-49c3-8e8e-d6963d7d33d6",
      "channel_type": "chat",
      "channel_product": "ms_teams",
      "channel_context": {
          "user_email": "gnanasuriyan.gnanaoli@freshworks.com",
          "channel_params": {
              "appUser": {
                  "role": 2,
                  "externalUserId": "7839866231326641430",
                  "profile": {
                      "profileUniqueId": "gnanasuriyan.gnanaoli@freshworks.com"
                  }
              },
              "metadata": {
                  "requestTag": "810f9772-fb86-4cb0-bbf8-0a785b3bd92f"
              },
              "requestId": "810f9772-fb86-4cb0-bbf8-0a785b3bd92f",
              "conversationId": 7839866231326573356,
              "client": {
                  "accountId": "610000826",
                  "channelUniqueId": "206ffbd8-29e2-41a4-9a3b-224985ea9640",
                  "applicationId": "3",
                  "channelId": "7839866231326565470"
              },
              "channelType": "MS_TEAMS",
              "event": "MESSAGE_RECEIVED",
              "receivedAt": 1631694607334,
              "subdomain": "channel-us",
              "format": "json",
              "controller": "answer_bot/channel",
              "action": "message"
          },
          "user_id": 1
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
      ]
    }.with_indifferent_access
  end

  describe '#call' do
    it 'sends simple message with summarized content' do
      @agent.make_current
      expected_payload = {
        channelId: 1234,
        channelType: "MS_TEAMS",
        to: "gnanasuriyan.gnanaoli@freshworks.com",
        message: {
          content: {
            type: "TEXT",
            text: "To check VPN client settings, follow these steps:\n\n1. Open the VPN client software on your device.\n2. Look for the settings or configuration option in the menu or toolbar.\n3. Click on the settings or configuration option.\n4. Check the settings for the VPN client, such as the VPN server address, protocol, authentication method, and any other settings that may be relevant.\n5. Make any necessary changes to the settings and save them.\n\nIf you're unsure about any of the settings, you can consult the VPN provider's documentation or contact their customer support for assistance."
          }
        }
      }
      allow(VirtualAgent::App).to receive(:new).with(name: :msteams, tenant_id: nil).and_return(double('VirtualAgentApp', channel_id: 1234))
      allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: expected_payload).and_return(double('PostMessage', call: 'success'))
      expect(ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticlesMultiturn.new(params: params).call).to eq('success')
    end
  end

end
