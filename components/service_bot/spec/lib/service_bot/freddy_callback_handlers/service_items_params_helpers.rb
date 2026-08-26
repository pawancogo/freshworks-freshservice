# frozen_string_literal: true
module ServiceItemsParamsHelpers
  include Catalog::ItemHelper
  def service_item_params(input_items: nil, visibility: :published, size: 2)
    input_items ||= create_service_items(visibility: visibility, size: size)
    {
      'product' => 'freshservice', 'advice_callback_url' => 'https://surya-servicebot-staging-aug-2.freshmrr.com/answer_bot/freddy/slack/intent', 'account_id' => '1', 'group_id' => '797', 'query_text' => 'need adobe', 'query_text_locale' => 'en', 'intent_preferences' => {
        'smalltalk_enabled' => false, 'solution_articles_enabled' => true, 'solution_articles_include_private' => true, 'solution_articles_size' => 10, 'service_items_enabled' => true, 'service_items_include_private' => true, 'service_items_size' => 10, 'static_actions_enabled' => false, 'static_action_classes' => %w[fservice_agent_actions fservice_requester_actions], 'canned_responses_enabled' => false, 'canned_responses_size' => 3, 'include_solution_article_description' => true, 'include_service_item_description' => true
      }, 'conversation_id' => '8fb64d95-f077-41a5-b10c-4742c1a75cb9', 'message_id' => '1629278454.000200', 'channel_type' => 'chat', 'channel_product' => 'slack', 'channel_context' => { 'channel_unique_id' => 'ABCD1234',
        'user_email' => 'sample@freshservice.com', 'channel_id' => 7_839_866_231_326_566_167, 'channel_type' => 'SLACK', 'account_id' => 1, 'request_id' => 'd1d4820f-9806-4f85-bfb4-715a2a926b97', 'portal_id' => 797, 'recieved_at' => 1_629_278_455_030, 'fs_request_id' => '8ef25f64-5d6e-9323-bb06-b198dd5d26eb', 'user_id' => 9968, 'event_type' => 'app_mention', 'channel_message_id' => '1629278454.000200', 'channel_thread_id' => nil, 'group_id' => 7_839_866_231_326_582_371, 'scope' => 'GROUP'
      }, 'responses' => [{
        'message_id' => '69e4b26d-7aac-4fac-830e-c59431d97e49', 'trace_id' => 'b8f5e3c5-deda-46ba-a305-dd81efedb56d', 'intent_type' => 'service_items',
        'intent_meta' => {
          'service_items' => items_intent_meta(input_items)
        }
      }], 'id' => 'slack'
    }.with_indifferent_access
  end

  def create_service_items(visibility: :published, size: 2, group_visibility: nil)
    item_ids = (1..size).each_with_object([]) do |_index, output|
      output << create_service_item(create_service_category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[visibility], agent_group_visibility: group_visibility)
    end.map(&:id)
    Account.current.catalog_items.where(id: item_ids)
  end

  def items_intent_meta(items)
    items.each_with_object([]) do |item, output|
      output << {
        "id_at_source": item.id
      }
    end
  end

  def feedback_payload
    {
      feedback_type: 'advice',
      event_type: 'freshservice-acl-applied',
      event_source: 'freshservice',
      event_source_data: {},
      product: 'freshservice',
      account_id: Account.current.id.to_s,
      group_id: Portal.current&.id.to_s,
      trace_id: '123456789087',
      is_helpful: nil,
      event_data: {}
    }
  end

  def payload(service_items, solution_articles_enabled: true, scope: 'DM')
    {
      "query_text":"adobe indesign",
      "query_text_locale":"en",
      "intent_preferences":{
        "solution_articles_enabled": solution_articles_enabled,
        "service_items_enabled":true,
        "service_items_size":10
      },
      "user_id":1,
      "channel_product": "ms_teams",
      "channel_params":{
        "appUser":{
          "role":2,
          "externalUserId":"6456360425812339590",
          "profile":{
            "profileUniqueId":"ss@freshservice.com"
          }
        }
      },
      "channel_context":{
        "intent_preferences":{
          "solution_articles_enabled": solution_articles_enabled,
          "service_items_enabled":true
        },
        "scope": scope,
        "channel_type": "MS_TEAMS"
      },
      "responses":[
        {
          "intent_type":"service_items",
          "intent_meta":{
            "service_items": service_items
          },
          "keyword_query":"adobe indesign",
          "nlu_intent":"keyword"
        }
      ]
    }
  end

  def intent_payload(service_items: {}, solution_articles_enabled: true, scope:)
    {
      "query_text":"adobe indesign",
      "query_text_locale":"en",
      "channel_type": "chat",
      "channel_product": "slack",
      "intent_preferences":{
        "solution_articles_enabled": solution_articles_enabled,
        "service_items_enabled":true,
        "service_items_size":10
      },
      "user_id":1,
      "channel_params":{
        "appUser":{
          "role":2,
          "externalUserId":"6456360425812339590",
          "profile":{
            "profileUniqueId":"ss@freshservice.com"
          }
        }
      },
      "channel_context":{
        "channel_unique_id": "ABCD1234",
        "user_email": "rehaan.haider@freshworks.com",
        "account_id": 2,
        "request_id": "d8a0b91f-00c6-42c7-acfc-4b483249bf0f",
        "portal_id": 8,
        "fs_request_id": "933a5a00-55c7-4218-bf13-0bb2a5e87c0c",
        "user_id": 9,
        "event_type": "message_received",
        "scope": scope,
        "channel_type": "SLACK",
        "channel_id": 12345,
        "intent_preferences":{
          "solution_articles_enabled": solution_articles_enabled,
          "service_items_enabled":true
        }
      },
      "responses":[
        {
          "intent_type":"service_items",
          "intent_meta":{
            "service_items": service_items
          },
          "keyword_query":"adobe indesign",
          "nlu_intent":"keyword"
        }
      ]
    }
  end

  def stub_catalog_item_icon_url
    icon_url = 'https://assets1.freshpo.com/assets/cdn-ignored/sprites/service-catalog/services-default-acf61fdd9817cb731e8c2c5c7ebe6927e51be5f1a2b1f8a0182adabd98a28a60.png'
    allow_any_instance_of(Catalog::Item).to receive(:icon_url).and_return(icon_url)
  end

  def translated_values
    {
      "few_service_items_related_to_query": "Hier sind einige Serviceelemente zu Ihrer Anfrage",
      "search_solution_article": "Lösungsartikel suchen",
      "raise_a_ticket": "Ein Ticket einstellen",
      "place_request": "Anfrage stellen",
      "above_doesnt_help_you_can_try": "Wenn das Obige nicht hilft, können Sie auch die folgenden Optionen ausprobieren:",
      "search_for_solution_article": "Lösungsartikel suchen für \"adobe indesign\"",
      "more_service_items": "📦 Weitere Serviceelemente",
      "show_more_service_items": "Weitere Serviceelemente für Ihre Anfrage werden angezeigt",
      "search_on_portal": "Suche auf Portal ↗️",
      "feedback_controls": {
        "more_service_items": false,
        "search_on_portal": true,
        "search_solution_articles": true,
        "ask_feedback": true
      }
    }
  end
end
