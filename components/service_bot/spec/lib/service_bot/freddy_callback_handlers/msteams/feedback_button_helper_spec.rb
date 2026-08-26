# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::FeedbackButtonHelper do
  include ServiceBot::FreddyCallbackHandlers::Msteams::FeedbackButtonHelper

  def params(scope:)
    {
      'query_text': 'adobe indesign',
      'query_text_locale': 'en',
      'intent_preferences': {
        'solution_articles_enabled': true,
        'service_items_enabled': true,
        'service_items_size': 10
      },
      'channel_product': 'ms_teams',
      'conversation_id': '1234',
      'message_id': '12345',
      'channel_context': {
        'user_email': 'sample@freshservice.com',
        'account_id': '1',
        'request_id': nil,
        'portal_id': 27000006048,
        'fs_request_id': '6295a1ec-6cde-9dd3-9c42-23c652748dd0',
        'group_id': '1234',
        'user_id': 8,
        'intent_preferences': {
          'solution_articles_enabled': true,
          'service_items_enabled': true,
        },
        scope: scope,
        'channel_type': 'MS_TEAMS',
      },
      'responses': [
        {
          'message_text': 'Hi',
          'intent_type': 'unknown',
          intent_meta: {
            status: 'error'
          },
          'keyword_query': 'adobe indesign',
          'nlu_intent': 'unknown',
          'trace_id': 'c264cafa-17f7-460b-9edc-1a3f5435ea0b'
        }
      ]
    }.with_indifferent_access
  end

  context 'when post_feedback_buttons method is called' do
    it 'calls PostMessage action' do
      @params = params(scope: 'DM')
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).once.and_return(double('PostMessage', call: 'success'))
      post_feedback_buttons
    end
  end

  context 'when feedback_buttons_params method is called' do
    it 'returns feedback buttons params' do
      @params = params(scope: 'DM')
      expect(feedback_buttons_params).to eq({ channel_unique_id: nil, trace_id: '12345', conversation_id: '1234', scope: 'DM', query_text: 'adobe indesign' })
    end
  end

  context 'when feedback_buttons_payload method is called' do
    context 'when scope is DM' do
      it 'returns DM payload' do
        @params = params(scope: 'DM')
        expected_value = { is_markdown: true, body: { 'MS_TEAMS' => { 'type' => 'ADAPTIVE_CARD', 'card_info' => { 'type' => 'AdaptiveCard', 'version' => '1.2', 'msteams' => { 'width' => 'Full' }, '$schema' => 'http://adaptivecards.io/schemas/adaptive-card.json', 'body' => [{ 'type' => 'Container', 'spacing' => 'ExtraLarge', 'items' => [{ 'type' => 'ActionSet', 'actions' => [{ 'type' => 'Action.Submit', 'title' => '👍', 'data' => { 'trace_id' => '12345', 'query_text' => 'adobe indesign', 'channel_unique_id' => nil, 'conversation_id' => '1234', 'channel_type' => nil, 'scope' => 'DM', 'data' => nil, 'context' => nil, 'is_helpful' => true, 'action_id' => 'FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES' } }, { 'type' => 'Action.Submit', 'title' => '👎', 'data' => { 'trace_id' => '12345', 'query_text' => 'adobe indesign', 'channel_unique_id' => nil, 'conversation_id' => '1234', 'channel_type' => nil, 'scope' => 'DM', 'data' => nil, 'context' => nil, 'is_helpful' => false, 'action_id' => 'FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO' } }] }], 'separator' => true, 'minHeight' => '1px', 'verticalContentAlignment' => 'Bottom' }] } } }, realm: 'ms_teams', user_email: 'sample@freshservice.com', act_as: 'bot' }
        expect(feedback_buttons_payload).to eq(expected_value)
      end
    end

    context 'when scope is GROUP' do
      it 'returns GROUP payload' do
        @params = params(scope: 'GROUP')
        expected_value = { is_markdown: true, body: { 'MS_TEAMS' => { 'type' => 'ADAPTIVE_CARD', 'card_info' => { 'type' => 'AdaptiveCard', 'version' => '1.2', 'msteams' => { 'width' => 'Full' }, '$schema' => 'http://adaptivecards.io/schemas/adaptive-card.json', 'body' => [{ 'type' => 'Container', 'spacing' => 'ExtraLarge', 'items' => [{ 'type' => 'ActionSet', 'actions' => [{ 'type' => 'Action.Submit', 'title' => '👍', 'data' => { 'trace_id' => '12345', 'query_text' => 'adobe indesign', 'channel_unique_id' => nil, 'conversation_id' => '1234', 'channel_type' => nil, 'scope' => 'GROUP', 'data' => nil, 'context' => nil, 'is_helpful' => true, 'action_id' => 'FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES' } }, { 'type' => 'Action.Submit', 'title' => '👎', 'data' => { 'trace_id' => '12345', 'query_text' => 'adobe indesign', 'channel_unique_id' => nil, 'conversation_id' => '1234', 'channel_type' => nil, 'scope' => 'GROUP', 'data' => nil, 'context' => nil, 'is_helpful' => false, 'action_id' => 'FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO' } }] }], 'separator' => true, 'minHeight' => '1px', 'verticalContentAlignment' => 'Bottom' }] } } }, realm: 'ms_teams', realm_thread_id: nil, group_id: '1234', act_as: 'bot' }
        expect(feedback_buttons_payload).to eq(expected_value)
      end
    end
  end
end
