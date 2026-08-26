# frozen_string_literal: true
module StaticActionsIntentPayloadHelper
  def payload(query: nil, action: nil, scope: 'DM')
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
            channelId: '1234'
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
        "channel_type": "MS_TEAMS",
      },
      responses: [
        {
          message_id: '399f103f-a7f2-4839-8541-b8dba3c640c3',
          trace_id: 'c264cafa-17f7-460b-9edc-1a3f5435ea0b',
          intent_type: 'static_actions',
          intent_meta: {
            action_class: 'fservice_requester_actions',
            action: action.presence || 'show_my_tickets'
          },
          keyword_query: query.presence || "adobe indesign",
          nlu_intent: 'static_actions'
        }
      ]
    }.with_indifferent_access
  end

  def ticket_not_found(user)
    { is_markdown: true, body: { "MS_TEAMS" => { "type" => "MESSAGE", "text" => "Sorry! I couldn't find the ticket you're looking for. Is there anything else I could do?" } }, realm: "ms_teams", user_email: 'sample@freshservice.com', act_as: "bot" }
  end
end
