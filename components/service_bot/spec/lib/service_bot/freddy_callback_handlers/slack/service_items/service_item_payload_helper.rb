# frozen_string_literal: true

module ServiceItemPayloadHelper
  def channel_context(scope: 'GROUP')
    {
      channel_thread_id: '1234',
      channel_message_id: '9876',
      group_id: '1234',
      channel_type: 'slack',
      scope: scope
    }
  end

  def template_params(item_params, scope)
    {
      items: item_params,
      service_catalog_url:'https://test.freshservice.com/support/catalog/items?trace_id=c9e74805-22c9-461a-bc63-df590fac4fb4',
      action_id:'FS_SERVICE_BOT_PLACE_SERVICE_REQUEST_IN_GROUP',
      parent_thread_id:'1619234382.000400',
      group_id:1234,
      trace_id:'c9e74805-22c9-461a-bc63-df590fac4fb4',
      raise_ticket:"FS_SERVICE_BOT_RAISE_A_TICKET_IN_#{scope}",
      query_text:'need adobe',
      user_email: 'test@freshservice.com'
    }
  end

  def single_item
    [{
      id:1,
      display_id:1,
      name:'Adobe Illustrator CC',
      short_description:'Request for Adobe Illustrator CC',
      url:' <https://test.freshservice.com/support/catalog/items/10?trace_id=c9e74805-22c9-461a-bc63-df590fac4fb4|*Adobe Illustrator CC*>\n\n',
      icon_url:'https://assets2.freshgenie.com/assets/cdn-ignored/sprites/service-catalog/desktop-b33049615ae3485fcea955becc7119c2db2275a10807c796b7f2e7168692e007.png',
      cost:'$2500.00'
    }]
  end

  def multiple_item
    [{
      id:1,
      display_id:1,
      name:'Adobe Illustrator CC',
      short_description:'Request for Adobe Illustrator CC',
      url:' <https://test.freshservice.com/support/catalog/items/10?trace_id=c9e74805-22c9-461a-bc63-df590fac4fb4|*Adobe Illustrator CC*>\n\n',
      icon_url:'https://assets2.freshgenie.com/assets/cdn-ignored/sprites/service-catalog/desktop-b33049615ae3485fcea955becc7119c2db2275a10807c796b7f2e7168692e007.png',
      cost:'$2500.00'
    },
    {
      id:2,
      display_id:2,
      name:'Adobe indesign',
      short_description:'Raise a request to install Adobe Indesign',
      url:' <https://test.freshservice.com/support/catalog/items/10?trace_id=c9e74805-22c9-461a-bc63-df590fac4fb4|*Adobe indesign*>\n\n',
      icon_url:'https://assets2.freshgenie.com/assets/cdn-ignored/sprites/service-catalog/desktop-b33049615ae3485fcea955becc7119c2db2275a10807c796b7f2e7168692e007.png',
      cost:nil
    }]
  end

  def payload(item = nil, scope: nil)
    {
        'product': 'freshservice',
        'advice_callback_url': 'https://vachannel1.freshmrr.com/answer_bot/freddy/slack/intent',
        'query_text': 'I need adobe',
        'query_text_locale': 'en',
        'intent_preferences': { 'smalltalk_enabled': false, 'solution_articles_enabled': true, 'solution_articles_include_private': true, 'solution_articles_size': 10, 'service_items_enabled': true, 'service_items_include_private': true, 'service_items_size': 10, 'static_actions_enabled': false,
          'static_action_classes':  %w(fservice_agent_actions fservice_requester_actions),
          'canned_responses_enabled': false, 'canned_responses_size': 3, 'include_solution_article_description': true, 'include_service_item_description': true
        },
        'conversation_id': '731c638b-a234-47ef-aefe-67c2bb0b1d79',
        'message_id': '1629260389.001100',
        'channel_type': 'chat',
        'channel_product': 'slack',
        'channel_context': channel_context(scope: scope),
        'responses': [
          {
            'message_id': '9a4ba763-1b9a-4ceb-9fc2-e4f9b015f76b',
            'trace_id': 'c9e74805-22c9-461a-bc63-df590fac4fb4',
            'intent_type': 'service_items',
            'intent_meta': {
              'service_items': item.nil? ? {} : service_items(item)
            }
          }
        ],
        'id': 'slack'
      }
  end

  def service_items(item)
    [{
        'id_at_source': item.id,
        'source_product': 'freshservice',
        'locale': 'en',
        'title_text': item.name,
        'short_description_text': item.short_description,
        'description_text': item.description,
        'links': [
            "https://test.freshservice.com/support/catalog/items/#{item.display_id}"
        ]
    }]
  end
end
