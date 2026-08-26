# frozen_string_literal: true
module HybridIntentPayloadHelper
  def payload(intent_meta_params, scope: "DM")
    {
      "product": "freshservice",
      "advice_callback_url": "https://surya-servicebot-staging-aug-2.freshmrr.com/answer_bot/freddy/slack/intent",
      "account_id": "1",
      "group_id": "797",
      "query_text": "printer issues",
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
        "static_action_classes": %w[fservice_agent_actions fservice_requester_actions],
        "canned_responses_enabled": false,
        "canned_responses_size": 10,
        "include_solution_article_description": true,
        "include_service_item_description": true
      },
      "conversation_id": "0c48141d-7d3b-47d5-9cdf-6d6803227e8a",
      "message_id": "214fa05d-392e-4281-a9f9-21f5d708d8be",
      "channel_type": "chat",
      "channel_product": "slack",
      "channel_context": {
        "channel_unique_id": 'ABCD1234',
        "user_email": "sample@freshservice.com",
        "channel_id": 7839866231326568286,
        "channel_type": "SLACK",
        "account_id": 1,
        "request_id": "b811bb49-5f57-4c60-9fa5-3a43181cdbff",
        "portal_id": 797,
        "recieved_at": 1632495117620,
        "fs_request_id": "d26fbab3-07b4-4718-a318-b5ed76948076",
        "user_id": 1,
        "event_type": "message_received",
        "scope": scope,
        "markdown_text": "VPN Issues <FC_EMAIL:sample@freshservice.com>"
      }.with_indifferent_access,
      "responses": [
        {
          "message_id": "bd5dddcd-da95-4db9-ac3b-d650905c5cf5",
          "trace_id": "214fa05d-392e-4281-a9f9-21f5d708d8be",
          "intent_type": "hybrid",
          "intent_meta": {
            "hybrid": intent_meta_params

          }
        }
      ],
      "id": "slack"
    }.with_indifferent_access
  end

  def feedback_payload(articles:, items:, trace_id:)
    {
      feedback_type: 'advice',
      event_type: 'freshservice-acl-applied',
      event_source: 'freshservice',
      event_source_data: {},
      product: 'freshservice',
      account_id: Account.current.id.to_s,
      group_id: Portal.current&.id.to_s,
      trace_id: trace_id,
      is_helpful: nil,
      event_data: {
        "articles": articles,
        "service_items": items
      }
    }
  end
end
