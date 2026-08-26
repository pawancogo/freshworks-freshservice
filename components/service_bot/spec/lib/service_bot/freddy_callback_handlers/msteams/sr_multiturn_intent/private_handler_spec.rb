# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::SrMultiturnIntent::PrivateHandler do
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def params(scope: 'DM')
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
          'nlu_intent': 'service_items'
        }
      ]
    }.with_indifferent_access
  end

  def expected_multi_turn_payload
    { is_markdown: true, body: { "MS_TEAMS" => { "type" => "ADAPTIVE_CARD", "card_info" => { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "I have found these services items from my library. Please select one to proceed. \n\n1 - Adobe Photoshop CS6\n\n2 - Adobe Premiere Pro CC\n\n3 - Adobe indesign\n\n4 - Adobe Illustrator CC", "wrap" => true }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "items" => [{ "type" => "TextBlock", "text" => "*AI generated content*", "size" => "Small", "horizontalAlignment" => "Right", "isSubtle" => true }] }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.4", "msteams" => { "width" => "Full" } } } }, realm: "ms_teams", user_email: "sample@freshservice.com", act_as: "bot" }
  end

  def group_scope_switch_ref_id
    ServiceBot.va_scope_switch_ref_id('9c5b78ac-ccc6-48cc-808e-2b3915fb199d')
  end

  describe '#call' do
    context 'when scope is GROUP' do
      before do
        @agent.make_current
        allow(BaseRedis).to receive(:set_key_and_expiry)
        allow(ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder).to receive(:new)
          .and_return(double(call: 'ctx-msg'))
      end

      it 'posts Freddy context-switch event for group scope' do
        allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
        expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).to receive(:new)
          .with(params: params(scope: 'GROUP'))
          .and_return(double('FreddyContextSwitchEvent', call: true))
        allow(ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder).to receive(:new).and_return(
          double('ContextSwitchMessageBuilder', call: 'ctx-msg')
        )
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).at_least(:once).and_return(double('PostMessage', call: 'success'))

        described_class.new(params: params(scope: 'GROUP')).call
      end

      it 'post ask user to check DM in channel and multiturn message to DM' do
        allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
        allow(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).to receive(:new)
          .and_return(double(call: true))
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).twice.and_return(double('PostMessage', call: 'success'))
        expect(ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder).to receive(:new).with(params: params(scope: 'GROUP')).and_return(double('ContextSwitchMessageBuilder', call: 'success'))
        private_handler = ServiceBot::FreddyCallbackHandlers::Msteams::SrMultiturnIntent::PrivateHandler.new(params: params(scope: 'GROUP'))
        private_handler.call
      end

      it 'post multiturn response to DM' do
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(false)
        allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
        private_handler = ServiceBot::FreddyCallbackHandlers::Msteams::SrMultiturnIntent::PrivateHandler.new(params: params(scope: 'GROUP'))
        expect(private_handler.send(:payload)).to eq(
          is_markdown: true,
          body: {
            'MS_TEAMS' => {
              'type' => 'ADAPTIVE_CARD',
              'card_info' => {
                'type' => 'AdaptiveCard',
                'body' => [
                  {
                    'type' => 'Container',
                    'items' => [{ 'type' => 'TextBlock', 'text' => 'ctx-msg', 'wrap' => true }]
                  },
                  {
                    'type' => 'Container',
                    'items' => [
                      {
                        'type' => 'TextBlock',
                        'text' => 'I have found these services items from my library. Please select one to proceed. ' \
                                  "\n\n1 - Adobe Photoshop CS6\n\n2 - Adobe Premiere Pro CC\n\n3 - Adobe indesign\n\n" \
                                  '4 - Adobe Illustrator CC',
                        'wrap' => true
                      }
                    ]
                  }
                ],
                '$schema' => 'http://adaptivecards.io/schemas/adaptive-card.json',
                'version' => '1.4',
                'msteams' => { 'width' => 'Full' }
              }
            }
          },
          realm: 'ms_teams',
          user_email: 'sample@freshservice.com',
          act_as: 'bot',
          reference_id: group_scope_switch_ref_id
        )
        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: 'success'))
        allow(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).to receive(:new)
          .and_return(double(call: true))

        private_handler.call
      end
    end

    context 'when scope is DM' do
      it 'posts multiturn response to DM' do
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
        allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: expected_multi_turn_payload).and_return(double('PostMessage', call: 'success'))
        private_handler = ServiceBot::FreddyCallbackHandlers::Msteams::SrMultiturnIntent::PrivateHandler.new(params: params)
        private_handler.call
      end
    end
  end

  describe '#payload' do
    let(:params) { { channel_context: { fs_request_id: 'abc-123' } }.with_indifferent_access }
    subject(:handler) { described_class.new(params: params) }

    before do
      allow(handler).to receive(:message).and_return('some_value')
      allow(handler).to receive(:context_switch_message).and_return('context_switch_message')
      allow(Account.current).to receive(:conversational_support_in_msteams_channel?).and_return(true)
    end

    context 'when mee_msteams_streaming? is true' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(true)
        allow(handler).to receive(:dm_or_streaming_payload).and_return(:streaming_payload_result)
      end

      it 'calls dm_or_streaming_payload and returns its result' do
        expect(handler.send(:payload)).to eq(:streaming_payload_result)
      end
    end

    context 'when mee_msteams_streaming? is false' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
        allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:teams_dm_payload).and_return(:dm_payload_result)
      end

      it 'builds and returns teams_dm_payload from MessagePayloadFactory' do
        expect(handler.send(:payload)).to eq(:dm_payload_result)
      end
    end
  end

  describe '#va_scope_switch_ref_id' do
    it 'sets reference_id from ServiceBot.va_scope_switch_ref_id when group scope' do
      allow(ServiceBot).to receive(:va_scope_switch_ref_id).with('9c5b78ac-ccc6-48cc-808e-2b3915fb199d').and_return('va-scope-ref')

      h = described_class.new(params: params(scope: 'GROUP'))
      expect(h.send(:va_scope_switch_ref_id)).to eq(reference_id: 'va-scope-ref')
    end

    it 'returns nil reference_id when scope is DM' do
      h = described_class.new(params: params(scope: 'DM'))
      expect(h.send(:va_scope_switch_ref_id)).to eq(reference_id: nil)
    end
  end
end
