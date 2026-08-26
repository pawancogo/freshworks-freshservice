# frozen_string_literal: true
module PayloadHelper
  def static_action_params(options = {})
    {
      "product": "freshservice",
      "advice_callback_url": "https://share-srh.freshttl.com/answer_bot/freddy/slack/intent",
      "account_id": "1",
      "group_id": "11",
      "query_text": "show my tickets",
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
        "include_service_item_description": true,
        "hybrid_response_enabled": true,
        "hybrid_response_size": 10
      },
      "conversation_id": "2cb0710b-8118-4e78-b7fa-be9a53031c7b",
      "message_id": "1671084021.359989",
      "channel_type": "chat",
      "channel_product": "slack",
      "channel_context": {
        "channel_unique_id": 'ABCD1234',
        "user_email": User.current.email,
        "account_id": Account.current.id,
        "request_id": "385bf2fb-a431-4a63-9954-2a9c75c3909c",
        "portal_id": 11,
        "fs_request_id": "2cfed4f3-a357-406b-9cc3-ead558ed24cc",
        "user_id": User.current.id,
        "event_type": options[:event_type] || "app_mention",
        "channel_message_id": "1671093826.779729",
        "channel_thread_id": nil,
        "group_id": 7839866231326657855,
        "scope": "GROUP",
        "channel_type": "SLACK",
        "channel_id": 7839866231326597202,
        "intent_preferences": {
          "solution_articles_enabled": true,
          "service_items_enabled": true
        }
      },
      "responses": [
        {
          "message_id": "a50a9d5b-e745-4896-ad5b-0fc2987d71b0",
          "trace_id": "65f38ca5-ae0f-47ae-8ed0-63b9901cd34d",
          "intent_type": "static_actions",
          "intent_meta": {
            "action_class": "fservice_requester_actions",
            "action": options[:action] || "show_my_tickets"
          },
          "keyword_query": "show tickets",
          "nlu_intent": "static_actions"
        }
      ],
      "id": "slack",
    }.with_indifferent_access
  end

  def proxy_obj
    Faraday::Response.new(status: 200, body: {})
  end
end
