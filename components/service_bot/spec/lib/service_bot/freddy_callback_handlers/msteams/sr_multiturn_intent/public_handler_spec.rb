# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::SrMultiturnIntent::PublicHandler do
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
      'query_text': 'i need adobe access',
      'parent_query_text': 'i need adobe access',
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
      'conversation_id': '9c5b78ac-ccc6-48cc-808e-2b3915fb199d',
      'message_id': 'e7e62c79-bbbf-464f-9905-2ab2672e3eb5',
      'channel_type': 'chat',
      'channel_product': 'ms_teams',
      'channel_context': {
        'user_email': 'sample@freshservice.com',
        'account_id': 1,
        'fs_request_id': 'cf76327b-2992-4d87-8af5-383ef3c72786',
        'user_id': 47270,
        'event_type': 'message_received',
        'scope': 'GROUP',
        'group_parent_id': '5946',
        'group_id': '7839866231326734264',
        'channel_type': 'MS_TEAMS',
        'channel_id': 7839866231326612000,
        'intent_preferences': {
          'solution_articles_enabled': true,
          'service_items_enabled': true
        }
      },
      'responses': [
        {
          'intent_type': 'service_request_multiturn',
          'intent_meta': {
            'service_items': [
              {
                'id_at_source': '11'
              },
              {
                'id_at_source': '2'
              }
            ],
            'status': 'RELEVANCE_IN_PROGRESS'
          },
          'message_text': "I have found these services items from my library. Please select one to proceed. \n1 - Adobe Photoshop CS6\n2 - Adobe Premiere Pro CC\n3 - Adobe indesign\n4 - Adobe Illustrator CC",
          'nlu_intent': 'service_items'
        }
      ]
    }.with_indifferent_access
  end

  def expected_multi_turn_payload
    { is_markdown: true, body: { 'MS_TEAMS' => { 'type' => 'ADAPTIVE_CARD', 'text' => "I have found these services items from my library. Please select one to proceed. \n\n1 - Adobe Photoshop CS6\n\n2 - Adobe Premiere Pro CC\n\n3 - Adobe indesign\n\n4 - Adobe Illustrator CC"}}, realm: 'ms_teams', realm_thread_id: nil, group_id: '7839866231326734264', act_as: 'bot' }
  end

  describe '#call' do
    it 'posts multiturn response to channel' do
      allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('PostMessage', call: 'success'))
      ServiceBot::FreddyCallbackHandlers::Msteams::SrMultiturnIntent::PublicHandler.new(params: params).call
    end
  end
end
