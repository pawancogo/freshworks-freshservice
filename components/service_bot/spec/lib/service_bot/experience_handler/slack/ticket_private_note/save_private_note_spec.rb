# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::ExperienceHandler::Slack::TicketPrivateNote::SavePrivateNote do
  include TicketHelper

  let(:ticket) { create_ticket(responder_id: @agent.id) }
  let(:note_body) { Faker::Lorem.sentence }
  let(:params) do {
    'app_users' => [{'role' => 1, 'user_id' => 7839866231326660005, 'profile' => {'is_oauth_done' => 1, 'timezone' => 'Asia/Kolkata', 'bot' => false, 'profile_id' => 7839866231326659924, 'name' => 'ramya.vardhan', 'is_bot' => false, 'profile_unique_id' => 'ramya.vardhan@freshworks.com', 'external_user_id' => 'U030CDZHQRK'}, 'external_user_id' => '7839866231326660005'}],
    'client' => {'channel_unique_id' => 'T0300NN1EEB', 'account_id' => 860000000, 'account_domain' => 'freshstatusok2.freshstatusok.com', 'account_cname' => '', 'name' => 'freshstatusok2', 'owner_application_id' => 3, 'application_id' => 15, 'channel_id' => 7839866231326576955},
    'action_block' => {'payload_type' => 'view_submission', 'payload' => {'view' => {'submit' => {'emoji' => true, 'text' => 'Submit', 'type' => 'plain_text'}, 'blocks' => [{'blockId' => 'JaTz', 'text' => {'text' => '*To*', 'type' => 'mrkdwn', 'verbatim' => false}, 'type' => 'section', 'fields' => nil, 'accessory' => nil}, {'blockId' => 'jXDXJ', 'text' => {'text' => 'No Agent', 'type' => 'mrkdwn', 'verbatim' => false}, 'type' => 'section', 'fields' => nil, 'accessory' => nil}, {'blockId' => 'DUL', 'text' => {'text' => '*Subject*', 'type' => 'mrkdwn', 'verbatim' => false}, 'type' => 'section', 'fields' => nil, 'accessory' => nil}, {'blockId' => 'vYK', 'text' => {'text' => 'test', 'type' => 'mrkdwn', 'verbatim' => false}, 'type' => 'section', 'fields' => nil, 'accessory' => nil}, {'blockId' => 'private_note', 'dispatchAction' => false, 'hint' => nil, 'optional' => false, 'label' => {'emoji' => true, 'text' => 'Add Private Note', 'type' => 'plain_text'}, 'type' => 'input', 'element' => {'multiline' => true, 'minLength' => nil, 'actionId' => 'body', 'placeholder' => {'emoji' => true, 'text' => 'Enter your private note', 'type' => 'plain_text'}, 'type' => 'plain_text_input', 'initialValue' => nil, 'maxLength' => nil, 'dispatchActionConfig' => {'triggerActionsOn' => ['on_enter_pressed']}}}], 'externalId' => '', 'privateMetadata' => "{\"ticket_id\": #{ticket.display_id}}", 'type' => 'modal', 'title' => {'emoji' => true, 'text' => 'Add Private Note', 'type' => 'plain_text'}, 'clearOnClose' => false, 'previousViewId' => nil, 'appInstalledTeamId' => 'T0300NN1EEB', 'rootViewId' => 'V0329AG8D1P', 'submitDisabled' => nil, 'callbackId' => 'FS_SERVICE_BOT_ADD_PRIVATE_NOTE_IN_DM', 'teamId' => 'T0300NN1EEB', 'appId' => 'A01JPL1QGSK', 'notifyOnClose' => false, 'id' => 'V0329AG8D1P', 'state' => {'values' => {'private_note' => {'body' => {'selectedTime' => nil, 'selectedConversation' => nil, 'selectedChannel' => nil, 'selectedOptions' => nil, 'selectedUsers' => nil, 'selectedChannels' => nil, 'selectedUser' => nil, 'type' => 'plain_text_input', 'selectedDate' => nil, 'selectedConversations' => nil, 'value' => note_body, 'selectedOption' => nil}}}}, 'botId' => 'B030HLJGN0L', 'close' => {'emoji' => true, 'text' => 'Cancel', 'type' => 'plain_text'}, 'hash' => '1644221904.MANHyXxh'}, 'apiAppId' => 'A01JPL1QGSK', 'enterprise' => nil, 'triggerId' => '3050116591239.3000770048487.f429589a7c5644ead02dbd89b7ee38ca', 'enterpriseInstall' => false, 'team' => {'domain' => 'freshstatusok2', 'id' => 'T0300NN1EEB', 'enterpriseId' => nil, 'enterpriseName' => nil}, 'type' => 'view_submission', 'responseUrls' => nil, 'user' => {'teamId' => 'T0300NN1EEB', 'name' => 'ramya.vardhan', 'id' => 'U030CDZHQRK', 'username' => 'ramya.vardhan'}, 'cleared' => false, 'token' => 'dummy'},
                       'action_id' => 'FS_SERVICE_BOT_ADD_PRIVATE_NOTE_IN_DM',
                       'scope' => 'DM'},
    'channel_type' => 'SLACK',
    'request_id' => '991bcd7d-9f6b-4764-af81-c3b0a8375682',
    'version' => 'channel',
    'id' => 'slack'
  }.with_indifferent_access
  end

  context 'when current_user is agent and has privilege to add private note' do
    it 'returns add private note added modal' do
      @agent.make_current
      allow(@agent).to receive(:privilege?).and_return(true)
      expect(described_class.new(params: params).call).to eq({
                                                               "type": 'VIEW_UPDATE',
                                                               "view": SlackBlockKitBuilder.new(
                                                                 template: :ticket_private_note_sent,
                                                                 params: { ticket: ticket,
                                                                           url: Rails.application.routes.url_helpers.support_ticket_url(id: ticket.display_id, host: Account.current.host, protocol: 'https')
                                                                 }).render
                                                             })
      expect(ticket.notes.last.note_body.body).to eq(note_body)
    end
  end

  context 'when current_user is requester or does not have privilege to add private note' do
    it 'returns failure view modal' do
      add_new_user(@account).make_current
      expect(described_class.new(params: params).call).to eq({
                                                               "type": 'VIEW_UPDATE',
                                                               "view": SlackBlockKitBuilder.new(
                                                                 template: :ticket_private_note_failed,
                                                                 params: { error: I18n.t('integrations.slack_template.ticket.no_access') }
                                                               ).render
                                                             })
    end
  end
end
