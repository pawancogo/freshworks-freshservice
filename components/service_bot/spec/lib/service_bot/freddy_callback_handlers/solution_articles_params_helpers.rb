# frozen_string_literal: true
module SolutionArticlesParamsHelpers
  def create_articles(visibility: :anyone, size: 3)
    article_ids = (1..size).each_with_object([]) do |_index, output|
      output << new_article(visibility: visibility)
    end.map(&:id)
    Account.current.solution_articles.where(id: article_ids)
  end

  def new_article(visibility: :anyone)
    create_article(
      folder_id: create_folder(
        category_id: create_category.id,
        visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[visibility]
      ).id
    )
  end
  # rubocop:disable Style/StringLiterals, Metrics/MethodLength, Style/WordArray
  def article_params(visibility: :anyone, input_articles: nil, size: 3, service_items_enabled: true, event_type: "app_mention", scope: nil, summarized_content: nil, summarization_status: nil)
    input_articles = input_articles || create_articles(visibility: visibility, size: size)
    {
      "product": "freshservice",
      "advice_callback_url": "https://06fb3bae0ba6.ngrok.io/answer_bot/freddy/slack/intent",
      "account_id": "1",
      "group_id": "1000001468",
      "query_text": "printer issues",
      "query_text_locale": "en",
      "intent_preferences": {
        "smalltalk_enabled": true,
        "solution_articles_enabled": true,
        "solution_articles_include_private": true,
        "solution_articles_size": 10,
        "service_items_enabled": true,
        "service_items_include_private": true,
        "service_items_size": 10,
        "static_actions_enabled": true,
        "static_action_classes": ["fservice_agent_actions", "fservice_requester_actions"],
        "canned_responses_enabled": false,
        "canned_responses_size": 3,
        "include_solution_article_description": true,
        "include_service_item_description": true
      },
      "conversation_id": "391ac4a0-12ba-4e82-b455-c33948484bfd",
      "message_id": "88fbb5b6-efdc-49ae-8b05-de19d8f3c49b",
      "channel_type": "chat",
      "channel_product": "slack",
      "channel_context": {
        "channel_unique_id": "ABCD1234",
        "user_email": "sample@freshservice.com",
        "channel_id": 1569,
        "channel_type": "SLACK",
        "account_id": 26385,
        "request_id": "53dead53-292d-42f3-92e6-26a0a8aa0911",
        "portal_id": 1000001468,
        "recieved_at": 1619214860329,
        "fs_request_id": "34dee75b-a7fa-4751-bc94-4e570e0e86f7",
        "user_id": 1,
        "event_type": event_type,
        "scope": scope,
        "intent_preferences":{
          "solution_articles_enabled":true,
          "service_items_enabled": service_items_enabled
        },
        "channel_message_id": "1619234658.000500",
        "channel_thread_id": "1619234382.000400",
        "group_id": 1234
      },
      "responses": [{
        "message_id": "068622f9-d58f-406e-affe-5cf250bc85c4",
        "trace_id": "88fbb5b6-efdc-49ae-8b05-de19d8f3c49b",
        "intent_type": "solution_articles",
        "intent_meta": {
          "articles": intent_meta(input_articles),
          "summarized_content": summarized_content,
          "status": summarization_status
        }
      }],
      "id": "slack"
    }.with_indifferent_access
  end

  def intent_meta(articles)
    articles.each_with_object([]) do |article, output|
      output << {
        "id_at_source": article.id
      }
    end
  end

  def payload(solution_articles, service_items_enabled: true, summarized_content: nil, scope: 'DM')
    {
      "query_text":"mac issues",
      "query_text_locale":"en",
      "intent_preferences":{
        "service_items_enabled": service_items_enabled,
        "solution_articles_enabled":true,
        "solution_articles_size":10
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
          "solution_articles_enabled": true,
          "service_items_enabled":service_items_enabled
        }
      },
      "scope": scope,
      "channel_type": "MS_TEAMS",
      "responses":[
        {
          "intent_type":"solution_articles",
          "intent_meta":{
            "articles": solution_articles,
            "summarized_content": summarized_content
          },
          "keyword_query":"mac issues",
          "nlu_intent":"keyword"
        }
      ]
    }
  end

  def translated_values
    {
      "account_domain": "https://localhost.freshgenie.com",
      "read_full_article": "Den ganzen Artikel lesen",
      "few_articles_related_to_query": "Hier sind einige Artikel zu Ihrer Anfrage",
      "search_service_items": "Service-Elemente suchen",
      "above_doesnt_help_you_can_try": "Wenn das Obige nicht hilft, können Sie auch die folgenden Optionen ausprobieren:",
      "raise_a_ticket": "Ein Ticket einstellen",
      "search_for_service_items": "Serviceartikel suchen für \"printer issues\" suchen",
      "search_solution_article": "Lösungsartikel suchen",
      "place_request": "Anfrage stellen",
      "search_for_solution_article": "Lösungsartikel suchen für \"printer issues\"",
      "more_solution_articles": "📖​ Weitere Lösungsartikel",
      "more_service_items": "📦 Weitere Serviceelemente",
      "show_more_solution_articles": "Weitere Lösungsartikel für Ihre Anfrage werden angezeigt",
      "show_more_service_items": "Weitere Serviceelemente für Ihre Anfrage werden angezeigt",
      "search_on_portal": "Suche auf Portal ↗️",
      "feedback_controls": {
        "more_solution_articles": true,
        "search_on_portal": false,
        "search_service_items": true,
        "ask_feedback": true
      }
    }
  end

  # rubocop:enable Style/StringLiterals, Metrics/MethodLength, Style/WordArray

  def german_translation_values
    {
      "read_full_article": "Den ganzen Artikel lesen",
      "few_articles_related_to_query": "Hier sind einige Artikel zu Ihrer Anfrage",
      "search_service_items": "Service-Elemente suchen",
      "above_doesnt_help_you_can_try": "Wenn das Obige nicht hilft, können Sie auch die folgenden Optionen ausprobieren:",
      "raise_a_ticket": "Ein Ticket einstellen",
      "search_for_service_items": "Serviceartikel suchen für \"printer issues\" suchen",
      "search_solution_article": "Lösungsartikel suchen",
      "place_request": "Anfrage stellen",
      "search_for_solution_article": "Lösungsartikel suchen für \"printer issues\"",
      "more_solution_articles": "📖​ Weitere Lösungsartikel",
      "more_service_items": "📦 Weitere Serviceelemente",
      "show_more_solution_articles": "Weitere Lösungsartikel für Ihre Anfrage werden angezeigt",
      "show_more_service_items": "Weitere Serviceelemente für Ihre Anfrage werden angezeigt",
      "search_on_portal": "Suche auf Portal ↗️",
      "let_me_know": "Lassen Sie mich wissen, ob das geholfen hat. Andernfalls stellen Sie bitte mehr Kontext bereit oder erkunden Sie andere Optionen.",
      "conversational_support": false
    }
  end

  def slack_group_channels_response
    {
      "data": {
        "items": [
          {
            "id": "1234",
            "realm_channel_id": "C02EZEH4EP9",
            "realm_channel_name": "general channel",
            "type": "PUBLIC",
            "is_archived": false
          },
          {
            "id": "7839866231326663258",
            "realm_channel_id": "C04KVED2MQF",
            "realm_channel_name": "summa-name",
            "type": "PRIVATE",
            "is_archived": false
          }
        ]
      }
    }.with_indifferent_access
  end

  def response_with_citations(article)
    { is_markdown: false, body: { 'SLACK' => { 'blocks' => [{ 'type' => 'section', 'text' => { 'type' => 'mrkdwn', 'text' => '@sample, continuing the conversation from *general channel* about this: *printer issues*' } }, { 'type' => 'divider' }, { 'type' => 'section', 'text' => { 'type' => 'mrkdwn', 'text' => 'this is sample summary' } }, { 'type' => 'divider' }, { 'type' => 'section', 'text' => { 'type' => 'mrkdwn', 'text' => '*View Sources*' } }, { 'type' => 'section', 'text' => { 'type' => 'mrkdwn', 'text' => ":book: <#{article.direct_url}?trace_id=88fbb5b6-efdc-49ae-8b05-de19d8f3c49b&conversation_id=391ac4a0-12ba-4e82-b455-c33948484bfd|*#{article.title}*>" } }] } }, realm: 'slack', user_email: 'sample@freshservice.com', realm_thread_id: nil, realm_workspace_id: 'ABCD1234', reference_id: nil, options: { unfurl_links: false, unfurl_media: false, link_names: false } }
  end

  def response_without_citations
    { is_markdown: false, body: { 'SLACK' => { 'blocks' => [{ 'type' => 'section', 'text' => { 'type' => 'mrkdwn', 'text' => '@sample, continuing the conversation from *general channel* about this: *printer issues*' } }, { 'type' => 'divider' }, { 'type' => 'section', 'text' => { 'type' => 'mrkdwn', 'text' => 'this is sample summary' } }] } }, realm: 'slack', user_email: 'sample@freshservice.com', realm_thread_id: nil, realm_workspace_id: 'ABCD1234', reference_id: nil, options: { unfurl_links: false, unfurl_media: false, link_names: false } }
  end

  def external_article_params(scope: 'DM', channel_type: 'SLACK')
    { 'account_id': '1', 'query_text': 'SSD', 'parent_query_text': 'I need a new laptop', 'query_text_locale': 'en', 'intent_preferences': { 'smalltalk_enabled': true, 'solution_articles_enabled': true, 'solution_articles_include_private': true, 'service_items_enabled': true, 'service_items_include_private': true, 'static_actions_enabled': true, 'chatgpt_enabled': true, 'conversational_form_fill': true, 'group_scope_multiturn_enabled': false }, 'conversation_id': '26858be1-1c8a-4ef2-82ad-5989f2fcade4', 'message_id': 'c2821ea0-1401-4436-85c7-a44c678841d7', 'channel_type': 'chat', 'channel_product': 'slack', 'channel_context': { 'user_email': 'sample@freshservice.com', 'account_id': 1, 'portal_id': 4, 'user_id': 113, 'timezone': '+05:30', 'event_type': 'message_received', 'scope': scope, 'channel_type': channel_type, 'channel_id': 7839866231326610000, 'group_id': 7839866231326721014, 'channel_thread_id': '1706775749.266499', 'intent_preferences': { 'solution_articles_enabled': true, 'service_items_enabled': true }, 'markdown_text': 'SSD' }, 'responses': [ { 'message_id': '110a84f6-46f0-41a7-be11-f53f752c278b', 'conversation_id': 'c53afd16-d773-4d73-90e9-8f2f208ea842', 'intent_type': 'solution_articles', 'intent_meta': { 'articles': [ { 'id_at_source': '23', 'document_uri': 'https://5rtlmc.sharepoint.com/sites/wifisiterehaan/SitePages/Wifi.aspx', 'source_type': 'external', 'title_text': 'hello' } ], 'summarized_content': 'Wi-Fi is a family of wireless network.', 'status': 'SUMMARY_RESPONSE' }, 'nlu_intent': 'solution_articles' } ] }.with_indifferent_access
  end
end
