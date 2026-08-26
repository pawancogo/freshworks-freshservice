# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::TicketPrivateNote::AddPrivateNote do
  include TicketHelper
  include NoteHelper

  let(:ticket) { create_ticket(responder_id: @agent.id) }
  let(:note_body) { Faker::Lorem.sentence }
  let(:params) do {
      'app_users' => [{'role' => 1, 'user_id' => 7839866231326660005, 'profile' => {'is_oauth_done' => 1, 'timezone' => 'Asia/Kolkata', 'bot' => false, 'profile_id' => 7839866231326659924, 'name' => 'ramya.vardhan', 'is_bot' => false, 'profile_unique_id' => 'ramya.vardhan@freshworks.com', 'external_user_id' => 'U030CDZHQRK'}, 'external_user_id' => '7839866231326660005'}],
      'client' => {'channel_unique_id' => 'T0300NN1EEB', 'account_id' => 860000000, 'account_domain' => 'freshstatusok2.freshstatusok.com', 'account_cname' => '', 'name' => 'freshstatusok2', 'owner_application_id' => 3, 'application_id' => 15, 'channel_id' => 7839866231326576955},
      'action_block' => { 'payload_type' => 'submit', 'scope' => 'personal', 'action_id' => 'message', 'payload' => {'type' => 'message', 'timestamp' => '2022-09-01T06:49:35.768Z', 'localTimestamp' => '2022-09-01T06:49:35.768Z', 'id' => 'f:a3e9c68f-062e-e95d-2934-05364cdeebfa', 'channelId' => 'msteams', 'serviceUrl' => 'https://smba.trafficmanager.net/in/', 'from' => {'id' => '29:1zO2V_D9_sOJMjOwAefXhkaR3q6OUCxxa68P5q-F3-l1xKAIxNNV725nV4j5PNeBqA4js19JIwOBu99Vnp_u5fQ', 'name' => 'agent msint', 'aadObjectId' => '01c56d53-7089-4047-9eb8-fd5405d58ac4'}, 'conversation' => {'conversationType' => 'personal', 'tenantId' => '2756e3b2-9696-4f83-be94-fb79894fd1f7', 'id' => 'a:1j4XjeLzE22JxL1CN5jYqeqWrUxty8ysut_syprA12hAXQEXW6JOVBLLyPWVBUhaICOi7tc6ZgyHhhq5SEFOYWSNXG5lpbmzIbMyXo4_FmxBCCdNfzpxJtMPnfeD9RTdz'}, 'recipient' => {'id' => '127', 'name' => 'teamsoce301'}, 'entities' => [{'locale' => 'en-US', 'country' => 'US', 'platform' => 'Web', 'timezone' => 'Asia/Calcutta', 'type' => 'clientInfo'}], 'channelData' => {'tenant' => {'id' => '2756e3b2-9696-4f83-be94-fb79894fd1f7'}, 'source' => {'name' => 'message'}, 'legacy' => {'replyToId' => '1:14N2qCoWMielKMo4H4XCGRUsBV0GaCuaOzJuymkCuaf8'}}, 'replyToId' => '1662014905575', 'value' => {'data' => {'id' => 'FS_SERVICE_BOT_TEAMS_OCS_TICKET_PRIVATE_NOTE_IN_DM'}, 'action_id' => 'FS_SERVICE_BOT_TEAMS_OCS_TICKET_PRIVATE_NOTE_IN_DM', 'value' => "{\"ticket_display_id\": #{ticket.display_id}}", 'private_note_text' => note_body}, 'locale' => 'en-US', 'localTimezone' => 'Asia/Calcutta', 'rawTimestamp' => '2022-09-01T06:49:35.768Z', 'rawLocalTimestamp' => '2022-09-01T12:19:35.768+05:30', 'callerId' => 'urn:botframework:azure'},
      'action_id' => 'FS_SERVICE_BOT_TEAMS_OCS_TICKET_PRIVATE_NOTE_IN_DM',
      'scope' => 'DM'},
      'channel_type' => 'MSTEAMS',
      'request_id' => '991bcd7d-9f6b-4764-af81-c3b0a8375682',
      'version' => 'channel',
      'id' => 'msteams'
    }.with_indifferent_access
  end

  context 'when current_user is agent and has privilege to add private note' do
    it 'add private note and send notification' do
      @agent.make_current
      expect(@agent).to receive(:privilege?).at_least(:once).and_return(true)
      obj = described_class.new(params: params)
      expect_any_instance_of(Ocs::MsTeams::DmScope::NotifyUsers).to receive(:call).once.and_return(true)
      expect_any_instance_of(Ocs::MsTeams::DmScope::Message::UpdateHook).to receive(:call).once.and_return(true)
      expect(obj.call).to be_truthy
      expect(ticket.notes.last.note_body.body).to eq(note_body)
    end
  end

  context 'when current_user is requester or does not have privilege to add private note' do
    it 'returns failure view modal' do
      @agent.make_current
      expect(@agent).to receive(:privilege?).at_least(:once).and_return(false)
      expect_any_instance_of(Ocs::MsTeams::DmScope::NotifyUsers).to receive(:call).once.and_return(true)
      expect_any_instance_of(Ocs::MsTeams::DmScope::Message::UpdateHook).to receive(:call).once.and_return(true)
      expect(described_class.new(params: params).call).to be_truthy
    end
  end
end
