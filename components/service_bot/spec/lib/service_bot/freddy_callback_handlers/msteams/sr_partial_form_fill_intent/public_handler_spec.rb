# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::SrPartialFormFillIntent::PublicHandler do
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def params
    {
      'product': 'freshservice',
      'advice_callback_url': 'https://va-ms-slack.freshttl.com/service_bot/freddy/intent',
      'account_id': '1',
      'group_id': '3635',
      'query_text': 'No change my name',
      'parent_query_text': 'i need to book a meeting room',
      'query_text_locale': 'en',
      'intent_preferences': {
        'smalltalk_enabled': true,
        'nlu_enabled': true,
        'solution_articles_enabled': true,
        'solution_articles_include_private': true,
        'solution_articles_size': 10,
        'service_items_enabled': true,
        'service_items_include_private': true,
        'service_items_size': 10,
        'static_actions_enabled': true,
        'static_action_classes': %w[fservice_agent_actions fservice_requester_actions]
      },
      'conversation_id': 'e515869d-5fbc-4dd8-83ae-38caa7f70544',
      'message_id': '84a6c0a1-8756-450b-8cb4-31f89d5ea809',
      'channel_type': 'chat',
      'channel_product': 'ms_teams',
      'channel_context': {
        'user_email': 'sample@freshservice.com',
        'account_id': 1,
        'request_id': 'f15c376c-cf9a-44b4-b818-03ba02007608',
        'portal_id': 3635,
        'fs_request_id': '63e62ad8-9da7-4db4-8b42-7646644c341c',
        'user_id': 47270,
        'timezone': '-05:00',
        'event_type': 'message_received',
        'scope': 'GROUP',
        'channel_type': 'MS_TEAMS',
        'channel_id': 7839866231326612000,
        'group_parent_id': '5946',
        'group_id': '7839866231326734264',
        'intent_preferences': {
          'solution_articles_enabled': true,
          'service_items_enabled': true
        }
      },
      'responses': [
        {
          'intent_type': 'create_service_request_partial_form',
          'intent_meta': {
            'service_item_id': '1',
            'fields': [
              {
                'name': 'cf_room_number_name_940003692',
                'value': 'meeting room 23'
              },
              {
                'name': 'cf_from_940003692',
                'value': '2023-12-12T15:00:00'
              },
              {
                'name': 'cf_to_940003692',
                'value': '2024-12-07T00:00:00'
              },
              {
                'name': 'cf_name_940003692',
                'value': 'rehaan haider'
              }
            ],
            'status': 'POST_FORM_FILLING_EDIT_FAILURE'
          },
          'nlu_intent': 'service_items'
        }
      ]
    }.with_indifferent_access
  end

  describe '#call' do
    it 'posts form fill response to channel' do
      @agent.make_current
      expected_payload = { is_markdown: true, body: { 'MS_TEAMS' => { 'type' => 'ADAPTIVE_CARD', 'card_info' => { 'type' => 'AdaptiveCard', '$schema' => 'http://adaptivecards.io/schemas/adaptive-card.json', 'version' => '1.2', 'msteams' => { 'width' => 'Full' }, 'body' => [{ 'type' => 'Container', 'items' => [{ 'type' => 'TextBlock', 'text' => 'Sure thing, here\'s the draft for you to edit and proceed.', 'wrap' => true }, { 'type' => 'ActionSet', 'actions' => [{ 'type' => 'Action.Submit', 'title' => 'Edit draft', 'data' => { 'msteams' => { 'type' => 'task/fetch' }, 'action_id' => 'FS_SERVICE_BOT_MSTEAMS_OPEN_REQUESTED_ITEMS_FORM_CONTINUE_IN_GROUP', 'display_id' => '1', 'trace_id' => '84a6c0a1-8756-450b-8cb4-31f89d5ea809', 'conversation_id' => 'e515869d-5fbc-4dd8-83ae-38caa7f70544', 'field_value_map' => '{}', 'freddy_feedback' => 'place_request_partial_form', 'ext_conversation_id' => nil, 'ext_conversation_type' => nil } }] }] }] } } }, realm: 'ms_teams', realm_thread_id: nil, group_id: '7839866231326734264', act_as: 'bot' }
      allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: expected_payload).and_return(double('PostMessage', call: 'success'))
      ServiceBot::FreddyCallbackHandlers::Msteams::SrPartialFormFillIntent::PublicHandler.new(params: params).call
    end
  end
end
