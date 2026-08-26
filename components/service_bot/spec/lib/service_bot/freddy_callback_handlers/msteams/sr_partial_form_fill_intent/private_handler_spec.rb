# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::SrPartialFormFillIntent::PrivateHandler do
  before { @agent.make_current }
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def params(item, scope: 'DM')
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
        'scope': scope,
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
            'service_item_id': item.id,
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

  def item_double(complex: false)
    double('Item', name: 'Sample', id: 1, display_id: 1, catalog_item_url: 'https://localhost.freshservice-dev.com/catalog/items/1', va_complex_form?: complex)
  end

  def validator_double
    double('Validator', valid_fields: [
      {
        'name' => 'employee_first_name',
        'value' => 'Surya'
      },
      {
        'name' => 'end_date',
        'value' => '2023-07-03T14:50:59+05:30'
      },
      {
        'name' => 'simple_date',
        'value' => '2023-07-01T14:50:59+05:30'
      }
    ],
           item_fields_map: {
             employee_first_name: double('employee_first_name', service_field_type: :custom_text),
             end_date: double('end_date', service_field_type: :custom_date_time, date_only?: false),
             simple_date: double('simple_date', service_field_type: :custom_date_time, date_only?: true)
           }.with_indifferent_access
    )
  end

  describe '#call' do
    context 'when scope is GROUP' do
      it 'post ask user to check DM in channel and review message to DM' do
        item = item_double
        input_params = params(item, scope: 'GROUP')
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(false)
        allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
        allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: input_params).and_return(validator_double)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).twice.and_return(double('PostMessage', call: 'success'))
        expect(ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder).to receive(:new).with(params: input_params).and_return(double('ContextSwitchMessageBuilder', call: 'success'))
        ServiceBot::FreddyCallbackHandlers::Msteams::SrPartialFormFillIntent::PrivateHandler.new(params: input_params).call
      end

      it 'post multiturn response to DM' do
        item = item_double
        input_params = params(item, scope: 'GROUP')
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
        allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
        expected_payload = { is_markdown: true, body: { "MS_TEAMS" => { "type" => "ADAPTIVE_CARD", "card_info" => { "type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => { "width" => "Full" }, "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Support, continuing the conversation from the channel about this: **No change my name**", "wrap" => true }] }, { "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Sure thing, here's the draft for you to edit and proceed.", "wrap" => true }, { "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "Edit draft", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_OPEN_REQUESTED_ITEMS_FORM_CONTINUE_IN_GROUP", "display_id" => "1", "trace_id" => "84a6c0a1-8756-450b-8cb4-31f89d5ea809", "conversation_id" => "e515869d-5fbc-4dd8-83ae-38caa7f70544", "field_value_map" => "{}", "freddy_feedback" => "place_request_partial_form", "ext_conversation_id" => nil, "ext_conversation_type" => nil } }] }] }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "items" => [{ "type" => "TextBlock", "text" => "*AI generated content*", "size" => "Small", "horizontalAlignment" => "Right", "isSubtle" => true }] }] }] } } }, realm: "ms_teams", user_email: "sample@freshservice.com", act_as: "bot" }
        private_handler = ServiceBot::FreddyCallbackHandlers::Msteams::SrPartialFormFillIntent::PrivateHandler.new(params: input_params)
        expect(private_handler.send(:post_form_fill_payload)).to eq(expected_payload)
        private_handler.call
      end
    end

    context 'when scope is DM' do
      it 'posts multiturn response to DM' do
        item = item_double
        input_params = params(item)
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(false)
        allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
        expected_payload = { is_markdown: true, body: { "MS_TEAMS" => { "type" => "ADAPTIVE_CARD", "card_info" => { "type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => { "width" => "Full" }, "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Sure thing, here's the draft for you to edit and proceed.", "wrap" => true }, { "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "Edit draft", "data" => { "msteams" => { "type" => "task/fetch" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_OPEN_REQUESTED_ITEMS_FORM_CONTINUE_IN_DM", "display_id" => "1", "trace_id" => "84a6c0a1-8756-450b-8cb4-31f89d5ea809", "conversation_id" => "e515869d-5fbc-4dd8-83ae-38caa7f70544", "field_value_map" => "{}", "freddy_feedback" => "place_request_partial_form", "ext_conversation_id" => nil, "ext_conversation_type" => nil } }] }] }] } } }, realm: "ms_teams", user_email: "sample@freshservice.com", act_as: "bot" }
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: expected_payload).and_return(double('PostMessage', call: 'success'))
        private_handler = ServiceBot::FreddyCallbackHandlers::Msteams::SrPartialFormFillIntent::PrivateHandler.new(params: input_params)
        private_handler.call
      end
    end

    context 'when intent type is complex' do
      it 'give browse_service_catalog_clicked freddy_feedback' do
        item = item_double
        input_params = params(item)
        input_params[:responses][0][:intent_type] = 'create_service_request_complex_form'
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(false)
        allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
        private_handler = ServiceBot::FreddyCallbackHandlers::Msteams::SrPartialFormFillIntent::PrivateHandler.new(params: input_params)
        expect(private_handler.send(:template_params)[:freddy_feedback]).to eq(:browse_service_catalog_clicked)
      end
    end
  end

  describe '#post_form_fill_payload' do
    let(:params) { { channel_context: { fs_request_id: 'abc-123' } }.with_indifferent_access }
    subject(:handler) { described_class.new(params: params) }

    before do
      allow(handler).to receive(:template_params).and_return({ message: 'message' })
      allow(handler).to receive(:context_switch_message).and_return('context_switch_message')
    end

    context 'when mee_msteams_streaming? is true' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(true)
        allow(handler).to receive(:dm_or_streaming_payload).and_return(:streaming_payload_result)
      end

      it 'calls dm_or_streaming_payload and returns its result' do
        expect(handler.send(:post_form_fill_payload)).to eq(:streaming_payload_result)
      end
    end

    context 'when mee_msteams_streaming? is false' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
        allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:teams_dm_payload).and_return(:dm_payload_result)
      end

      it 'builds and returns teams_dm_payload from MessagePayloadFactory' do
        expect(handler.send(:post_form_fill_payload)).to eq(:dm_payload_result)
      end
    end
  end
end
