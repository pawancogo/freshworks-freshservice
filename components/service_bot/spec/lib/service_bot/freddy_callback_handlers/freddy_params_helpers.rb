# frozen_string_literal: true
require_relative 'solution_articles_params_helpers'

module FreddyParamsHelpers
  include SolutionArticlesParamsHelpers
  # rubocop:disable Style/StringLiterals, Metrics/MethodLength, Style/WordArray
  def static_action_params
    {
      "product" => "freshservice",
      "advice_callback_url" => "https://surya-servicebot-staging-aug-2.freshmrr.com/answer_bot/freddy/slack/intent",
      "account_id" => "1",
      "group_id" => "797",
      "query_text" => "create a ticket",
      "query_text_locale" => "en",
      "intent_preferences" => {
        "smalltalk_enabled" => true,
        "solution_articles_enabled" => true,
        "solution_articles_include_private" => true,
        "solution_articles_size" => 10,
        "service_items_enabled" => true,
        "service_items_include_private" => true,
        "service_items_size" => 10,
        "static_actions_enabled" => true,
        "static_action_classes" => ["fservice_agent_actions", "fservice_requester_actions"],
        "canned_responses_enabled" => false,
        "canned_responses_size" => 3,
        "include_solution_article_description" => true,
        "include_service_item_description" => true
      },
      "conversation_id" => "83a44f2c-8591-469b-9d6d-58bbd2bacb8f",
      "message_id" => "1629274754.001700",
      "channel_type" => "chat",
      "channel_product" => "slack",
      "channel_context" => {
        "user_email" => "sample@freshservice.com",
        "channel_id" => 783986623132656616,
        "channel_type" => "SLACK",
        "account_id" => 1,
        "request_id" => "29553e51-4415-461f-af9b-98e8295fe9c9",
        "portal_id" => 797,
        "recieved_at" => 1629274754741,
        "fs_request_id" => "2a556a5e-5a4f-445d-966f-2eaa44d57ac5",
        "user_id" => 9968,
        "event_type" => "message_received",
        "scope" => "DM"
      },
      "responses" => [{
        "message_id" => "50fe9dd9-1c7d-4807-94c2-27f6e0b5ae49", "trace_id" => "a682447c-2ca8-4d52-85d2-e3e11d49a7d1", "intent_type" => "static_actions", "intent_meta" => {
            "action_class" => "fservice_requester_actions", "action" => "report_incident"
        }
      }],
      "id" => "slack"
    }.with_indifferent_access
  end

  def invalid_intent_params
    {
      "product" => "freshservice",
      "advice_callback_url" => "https://surya-servicebot-staging-aug-2.freshmrr.com/answer_bot/freddy/slack/intent",
      "account_id" => "1",
      "group_id" => "797",
      "query_text" => "create a ticket",
      "query_text_locale" => "en",
      "intent_preferences" => {
        "smalltalk_enabled" => true,
        "solution_articles_enabled" => true,
        "solution_articles_include_private" => true,
        "solution_articles_size" => 10,
        "service_items_enabled" => true,
        "service_items_include_private" => true,
        "service_items_size" => 10,
        "static_actions_enabled" => true,
        "static_action_classes" => ["fservice_agent_actions", "fservice_requester_actions"],
        "canned_responses_enabled" => false,
        "canned_responses_size" => 3,
        "include_solution_article_description" => true,
        "include_service_item_description" => true
      },
      "conversation_id" => "83a44f2c-8591-469b-9d6d-58bbd2bacb8f",
      "message_id" => "1629274754.001700",
      "channel_type" => "chat",
      "channel_product" => "slack",
      "channel_context" => {
        "user_email" => "sample@freshservice.com",
        "channel_id" => 783986623132656616,
        "channel_type" => "SLACK",
        "account_id" => 1,
        "request_id" => "29553e51-4415-461f-af9b-98e8295fe9c9",
        "portal_id" => 797,
        "recieved_at" => 1629274754741,
        "fs_request_id" => "2a556a5e-5a4f-445d-966f-2eaa44d57ac5",
        "user_id" => 9968,
        "event_type" => "message_received",
        "scope" => "DM"
      },
      "responses" => [{
        "message_id" => "50fe9dd9-1c7d-4807-94c2-27f6e0b5ae49", "trace_id" => "a682447c-2ca8-4d52-85d2-e3e11d49a7d1", "intent_type" => "invalid", "intent_meta" => {
            "action_class" => "fservice_requester_actions", "action" => "report_incident"
        }
      }],
      "id" => "slack"
    }.with_indifferent_access
  end

  def hybrid_intent_params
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
      "message_id": "1632495117.000900",
      "channel_type": "chat",
      "channel_product": "slack",
      "channel_context": {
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
        "scope": "DM"
      },
      "responses": [
        {
          "message_id": "214fa05d-392e-4281-a9f9-21f5d708d8be",
          "trace_id": "214fa05d-392e-4281-a9f9-21f5d708d8be",
          "intent_type": "hybrid",
          "intent_meta": {
            "hybrid": [
              {
                "id_at_source": "2",
                "document_type": "service_items"
              },
              {
                "id_at_source": "3",
                "document_type": "service_items"
              },
              {
                "id_at_source": "1",
                "document_type": "service_items"
              },
              {
                "id_at_source": "2",
                "document_type": "solution_articles"
              },
              {
                "id_at_source": "1",
                "document_type": "solution_articles"
              },
              {
                "id_at_source": "6",
                "document_type": "solution_articles"
              }
            ]
          }
        }
      ],
      "id": "slack"
    }.with_indifferent_access
  end
  # rubocop:enable Style/StringLiterals, Metrics/MethodLength, Style/WordArray
end
