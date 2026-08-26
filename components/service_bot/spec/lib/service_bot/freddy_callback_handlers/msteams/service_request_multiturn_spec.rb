# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::ServiceRequestMultiturn do

  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def params(scope: 'DM', status: 'FORM_FILLING_IN_PROGRESS')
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
        'scope': scope,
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
          'nlu_intent': 'service_items',
          'status': status
        }
      ]
    }.with_indifferent_access
  end

  describe '#call' do
    context 'when items are present' do
      context 'when scope is DM' do
        it 'calls private handler' do
          @agent.make_current
          expect(ServiceBot::FreddyCallbackHandlers::Msteams::SrMultiturnIntent::PrivateHandler).to receive(:new).with(params: params).and_return(double('PrivateHandler', call: 'success'))
          ServiceBot::FreddyCallbackHandlers::Msteams::ServiceRequestMultiturn.new(params: params).call
        end
      end

      context 'when scope is Group' do
        it 'calls public handler when status is RELEVANCE_IN_PROGRESS' do
          @agent.make_current
          request_params = params(scope: 'GROUP', status: 'RELEVANCE_IN_PROGRESS')
          expect(ServiceBot::FreddyCallbackHandlers::Msteams::SrMultiturnIntent::PublicHandler).to receive(:new).with(params: request_params).and_return(double('PrivateHandler', call: 'success'))
          ServiceBot::FreddyCallbackHandlers::Msteams::ServiceRequestMultiturn.new(params: request_params).call
        end

        it 'calls private handler when status is FORM_FILLING_IN_PROGRESS' do
          @agent.make_current
          request_params = params(scope: 'GROUP')
          expect(ServiceBot::FreddyCallbackHandlers::Msteams::SrMultiturnIntent::PublicHandler).to receive(:new).with(params: request_params).and_return(double('PrivateHandler', call: 'success'))
          ServiceBot::FreddyCallbackHandlers::Msteams::ServiceRequestMultiturn.new(params: request_params).call
        end
      end
    end
  end
end
