# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowAgentOptions do

  let(:obj) { described_class }
  before_all do
    Account.current.main_portal_from_cache.make_current
  end

  def payload
    {
      'product': 'freshservice',
      'advice_callback_url': 'https://acmecorp.freshttl.com/answer_bot/freddy/intent',
      'account_id': Account.current.id,
      'channel_context': {
        'user_email': User.current.email,
        'account_id': Account.current.id,
        'request_id': '1234',
        'portal_id': 4,
        'fs_request_id': '12345',
        'user_id': User.current.id,
        'event_type': 'message_received',
        'scope': 'DM',
        'channel_type': 'MS_TEAMS',
        'channel_id': '1234',
        'intent_preferences': {
          'solution_articles_enabled': true,
          'service_items_enabled': true
        }
      },
      'intent_meta': {
        'action_class': 'fservice_requester_actions',
        'action': 'show_my_tickets'
      },
      'keyword_query': 'tickets',
      'nlu_intent': 'static_actions'
    }
  end

  def expected_payload
    { is_markdown: true, body: { "MS_TEAMS" => { "type" => "ADAPTIVE_CARD", "card_info" => { "type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => { "width" => "Full" }, "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Would you like to see your list of **open** tickets?", "wrap" => true, "weight" => "Bolder", "fontType" => "Default", "size" => "Medium" }, { "type" => "TextBlock", "text" => "Choose an option to get started", "wrap" => true, "size" => "Medium", "spacing" => "Small" }] }, { "type" => "Container", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "Assigned to me", "data" => { "msteams" => { "type" => "messageBack", "displayText" => "Show open tickets assigned to me" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_AGENT_SHOW_ASSIGNED_TICKETS_IN_DM",  "event_type" => "message_received", "status" => "open" } }, { "type" => "Action.Submit", "title" => "Requested by me", "data" => { "msteams" => { "type" => "messageBack", "displayText" => "Show open tickets requested by me" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_AGENT_SHOW_REQUESTED_TICKETS_IN_DM",  "event_type" => "message_received", "status" => "open" } }] }] }] } } }, realm: "ms_teams", user_email: User.current.email, act_as: "bot" }
  end

  context 'call' do
    it 'post agent show options to channels' do
      @agent.make_current
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      agent_options = obj.new(params: payload, status: :open)
      agent_options.call
      payload = agent_options.send(:payload)
      expect(payload).to eq(expected_payload)
    end
  end

  describe '#payload' do
    let(:params) { { channel_context: { fs_request_id: 'abc-123', event_type: 'message_received' } }.with_indifferent_access }
    subject(:handler) { described_class.new(params: params, status: :open) }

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
end
