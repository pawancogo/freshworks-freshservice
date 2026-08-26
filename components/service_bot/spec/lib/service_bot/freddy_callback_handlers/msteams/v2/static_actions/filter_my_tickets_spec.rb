# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::FilterMyTickets do
  let(:obj) { described_class }
  before_all do
    Account.current.main_portal_from_cache.make_current
  end

  context 'when user is agent' do
    context 'when user does not have manage ticket permission' do
      it 'returns error response' do
        @agent.make_current
        allow_any_instance_of(User).to receive(:privilege?).and_return(false)
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        filter_my_tickets = obj.new(params: payload)
        expect(filter_my_tickets.send(:error_payload)).to eq(expected_agent_error_response)
        filter_my_tickets.call
      end
    end

    context 'when user is having manage ticket permission' do
      it 'returns agent filter tickets response' do
        @agent.make_current
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        filter_my_tickets = obj.new(params: payload)
        expect(filter_my_tickets.send(:agent_filters_options_payload)).to eq(expected_agent_success_response)
        filter_my_tickets.call
      end
    end
  end

  context 'when user is requester' do
    it 'returns requester filter ticket response' do
      add_new_user(@account, { active: true }).make_current
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      filter_my_tickets = obj.new(params: payload)
      expect(filter_my_tickets.send(:requester_payload)).to eq(expected_requester_success_response)
      filter_my_tickets.call
    end
  end

  def payload
    {
      "conversation_id": "12345",
      "channel_context": {
        "user_email": User.current.email,
        "account_id": Account.current.id,
        "request_id": "1234",
        "portal_id": 4,
        "fs_request_id": "12345",
        "user_id": User.current.id,
        "event_type": "message_received",
        "scope": "DM",
        "channel_type": "MS_TEAMS",
        "channel_id": '1234',
        "intent_preferences": {
          "solution_articles_enabled": true,
          "service_items_enabled": true
        }
      },
      "responses": [
        {
          "message_id": "8166d665-36a8-4801-8f54-f0084de68127",
          "trace_id": "627de4b7-562c-47bc-9b95-335fc44ae665",
          "intent_type": "static_actions",
          "intent_meta": {
            "action": "filter_my_tickets"
          }
        }
      ]
    }
  end

  def expected_agent_error_response
    { is_markdown: true, body: { "MS_TEAMS" => { "type" => "MESSAGE", "text" => "Sorry! Looks like you don't have the privilege to perform this action" } }, realm: "ms_teams", user_email: User.current.email, act_as: "bot" }
  end

  def expected_agent_success_response
    { is_markdown: true, body: { "MS_TEAMS" => { "type" => "ADAPTIVE_CARD", "card_info" => { "type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => { "width" => "Full" }, "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Apply filters to your tickets to get what you're looking for", "wrap" => true, "weight" => "Bolder", "spacing" => "None" }] }, { "type" => "Container", "items" => [{ "type" => "Input.ChoiceSet", "label" => "Priority", "id" => "priority", "wrap" => true, "isMultiSelect" => true, "choices" => [{ "title" => "Low", "value" => "1" }, { "title" => "Medium", "value" => "2" }, { "title" => "High", "value" => "3" }, { "title" => "Urgent", "value" => "4" }] }, { "type" => "Input.ChoiceSet", "label" => "Status", "id" => "status", "wrap" => true, "isMultiSelect" => true, "choices" => [{ "title" => "Open", "value" => "2" }, { "title" => "Pending", "value" => "3" }, { "title" => "Resolved", "value" => "4" }, { "title" => "Closed", "value" => "5" }] }] }, { "type" => "Container", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "Submit", "data" => { "msteams" => { "type" => "messageBack" },  "event_type" => "message_received", "action_id" => "FS_SERVICE_BOT_MSTEAMS_AGENT_FILTER_TICKETS" } }] }] }] } } }, realm: "ms_teams", user_email: User.current.email, act_as: "bot" }
  end

  def expected_requester_success_response
    { is_markdown: true, body: { "MS_TEAMS" => { "type" => "ADAPTIVE_CARD", "card_info" => { "type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => { "width" => "Full" }, "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Apply filters to your tickets to get what you're looking for", "wrap" => true, "weight" => "Bolder", "spacing" => "None" }] }, { "type" => "Container", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "Open & Pending", "data" => { "msteams" => { "type" => "messageBack", "displayText" => "Show my open tickets" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_REQUESTER_FILTER_TICKETS", "query_text" => "Show my open tickets", "trace_id" => "627de4b7-562c-47bc-9b95-335fc44ae665", "conversation_id" => "12345", "event_type" => "message_received" } }, { "type" => "Action.Submit", "title" => "Resolved", "data" => { "msteams" => { "type" => "messageBack", "displayText" => "Show my resolved tickets" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_REQUESTER_FILTER_TICKETS", "query_text" => "Show my resolved tickets", "trace_id" => "627de4b7-562c-47bc-9b95-335fc44ae665", "conversation_id" => "12345", "event_type" => "message_received" } }] }] }] } } }, realm: "ms_teams", user_email: User.current.email, act_as: "bot" }
  end

  describe '#requester_payload' do
    let(:params) { { conversation_id: 'conv-123', responses: [{ trace_id: 'trace-456', message_text: 'Hello world' }], channel_context: { fs_request_id: 'abc-123', event_type: 'slack_message' } }.with_indifferent_access }
    subject(:handler) { described_class.new(params: params) }

    before do
      allow(handler).to receive(:template_values).and_return({ some_key: 'some_value' })
    end

    context 'when mee_msteams_streaming? is true' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(true)
        allow(handler).to receive(:dm_or_streaming_payload).and_return(:streaming_payload_result)
      end

      it 'calls dm_or_streaming_payload and returns its result' do
        expect(handler.send(:requester_payload)).to eq(:streaming_payload_result)
      end
    end

    context 'when mee_msteams_streaming? is false' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
        allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:teams_dm_payload).and_return(:dm_payload_result)
      end

      it 'builds and returns teams_dm_payload from MessagePayloadFactory' do
        expect(handler.send(:requester_payload)).to eq(:dm_payload_result)
      end
    end
  end

  describe '#agent_filters_options_payload' do
    let(:params) { { channel_context: { fs_request_id: 'abc-123' } }.with_indifferent_access }
    subject(:handler) { described_class.new(params: params) }

    before do
      allow(handler).to receive(:template_params).and_return({ priorities: 'some_value', statuses: 'some_value', event_type: 'message_received' })
    end

    context 'when mee_msteams_streaming? is true' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(true)
        allow(handler).to receive(:dm_or_streaming_payload).and_return(:streaming_payload_result)
      end

      it 'calls dm_or_streaming_payload and returns its result' do
        expect(handler.send(:agent_filters_options_payload)).to eq(:streaming_payload_result)
      end
    end

    context 'when mee_msteams_streaming? is false' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
        allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:teams_dm_payload).and_return(:dm_payload_result)
      end

      it 'builds and returns teams_dm_payload from MessagePayloadFactory' do
        expect(handler.send(:agent_filters_options_payload)).to eq(:dm_payload_result)
      end
    end
  end

  describe '#error_payload' do
    let(:params) { { channel_context: { fs_request_id: 'abc-123' } }.with_indifferent_access }
    subject(:handler) { described_class.new(params: params) }

    context 'when mee_msteams_streaming? is true' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(true)
        allow(handler).to receive(:dm_or_streaming_payload).and_return(:streaming_payload_result)
      end

      it 'calls dm_or_streaming_payload and returns its result' do
        expect(handler.send(:error_payload)).to eq(:streaming_payload_result)
      end
    end

    context 'when mee_msteams_streaming? is false' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
        allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:teams_dm_payload).and_return(:dm_payload_result)
      end

      it 'builds and returns teams_dm_payload from MessagePayloadFactory' do
        expect(handler.send(:error_payload)).to eq(:dm_payload_result)
      end
    end
  end
end
