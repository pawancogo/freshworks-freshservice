# frozen_string_literal: true
module HybridIntentPayloadHelper
  def payload(intent_meta_params, scope:'DM')
    {
      product: 'freshservice',
      advice_callback_url: 'https://localhost.freshservice.com/answer_bot/freddy/intent',
      account_id: Account.current.id.to_s,
      group_id: '27000006048',
      query_text: 'adobe indesign',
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
          'fservice_requester_actions'
        ],
        canned_responses_enabled: false,
        canned_responses_size: 3,
        include_solution_article_description: true,
        include_service_item_description: true
      },
      conversation_id: '6456360425811625604',
      message_id: '7345442e-4e4c-4f51-84bc-7826180bc3ca',
      channel_type: 'chat',
      channel_product: 'ms_teams',
      channel_context: {
        user_email: 'sample@freshservice.com',
        account_id: Account.current.id.to_s,
        request_id: 'null',
        portal_id: '27000006048',
        fs_request_id: '6295a1ec-6cde-9dd3-9c42-23c652748dd0',
        user_id: User.current.id,
        channel_params: {
          appUser: {
            role: 2,
            externalUserId: '6456360425812339590',
            profile: {
              profileUniqueId: 'sample@freshservice.com'
            }
          },
          metadata: {
            requestTag: 'daf826d5-c3c3-4de2-83c6-614ce6d9b2db'
          },
          requestId: 'daf826d5-c3c3-4de2-83c6-614ce6d9b2db',
          conversationId: '6456360425811625604',
          client: {
            accountId: Account.current.id.to_s,
            channelUniqueId: 'b52a01b6-f1ac-4849-9b41-7883e8081047',
            applicationId: '3',
            channelId: '7839866231326590640'
          },
          channelType: 'MS_TEAMS',
          event: 'MESSAGE_RECEIVED',
          receivedAt: '1655367168950',
          subdomain: 'channel-ind',
          format: 'json',
          controller: 'answer_bot/channel',
          action: 'message'
        },
        intent_preferences: {
          solution_articles_enabled: true,
          service_items_enabled: true
        },
        "scope": scope,
        "channel_type": "MS_TEAMS"
      },
      responses: [
        {
          message_id: '399f103f-a7f2-4839-8541-b8dba3c640c3',
          trace_id: 'c264cafa-17f7-460b-9edc-1a3f5435ea0b',
          intent_type: 'hybrid',
          intent_meta: {
            hybrid: intent_meta_params
          },
          keyword_query: 'adobe indesign',
          nlu_intent: 'keyword'
        }
      ]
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

  def german_translation_values
    {
      "read_full_article": "Den ganzen Artikel lesen",
      "few_results_related_to_query": "Hier sind einige Ergebnisse zu Ihrer Anfrage",
      "above_doesnt_help_you_can_try": "Wenn das Obige nicht hilft, können Sie auch die folgenden Optionen ausprobieren:",
      "raise_a_ticket": "Ein Ticket einstellen",
      "place_request": "Anfrage stellen",
      "more_solution_articles": "📖​ Weitere Lösungsartikel",
      "more_service_items": "📦 Weitere Serviceelemente",
      "search_on_portal": "Suche auf Portal ↗️",
      "show_more_solution_articles": "Weitere Lösungsartikel für Ihre Anfrage werden angezeigt",
      "show_more_service_items": "Weitere Serviceelemente für Ihre Anfrage werden angezeigt",
    }
  end
end
