# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::ExperienceHandler::Slack::TicketPrivateNote::OpenModal do
  include TicketHelper

  let(:ticket) { create_ticket(responder_id: @agent.id) }
  let(:params) do {
      app_users: [ { role: 1, user_id: 7839866231326660005, profile: { is_oauth_done: 1, timezone: 'Asia/Kolkata', bot: false, profile_id: 7839866231326659924, name: 'ramya.vardhan', is_bot: false, profile_unique_id: 'ramya.vardhan@freshworks.com', external_user_id: 'U030CDZHQRK' }, external_user_id: '7839866231326660005'}],
      client: { channel_unique_id: 'T0300NN1EEB', account_id: 860000000, account_domain: 'freshstatusok2.freshstatusok.com', account_cname: '', name: 'freshstatusok2', owner_application_id: 3, application_id: 15, channel_id: 7839866231326576955 }, action_block:{ payload_type: 'block_actions', payload:{ container:{ ephemeral: false, attachmentId: nil, text: nil, type: 'message', messageTs: '1644215868.052749', app_unfurl: false, channelId: 'D030U0WNYKT'}, apiAppId: 'A01JPL1QGSK', enterprise: nil, triggerId: '3088285816208.3000770048487.2d6e984fec80ac1dfd0b812a6d2ed68c', channel: { name: 'directmessage', id: 'D030U0WNYKT' }, team:{ domain: 'freshstatusok2', id: 'T0300NN1EEB', enterpriseId: nil, enterpriseName: nil}, type: 'block_actions', message:{ itemType: nil, attachments: nil, unfurlLinks: false, replyUsersCount: nil, hidden: false, upload: false, purpose: nil, channel: nil, replyUsers: nil, type: 'message', displayAsBot: false, lastRead: nil, subscribed: false, file: nil, starred: false, subtype: nil, clientMsgId: nil, threadBroadcast: false, intro: false, pinnedTo: nil, root: nil, latestReply: nil, inviter: nil, text: 'Here is the ticket for your reference', botId: 'B030HLJGN0L', locked: false, wibblr: false, unfurlMedia: false, item: nil, edited: nil, blocks: [{blockId: 'GAa', text: {text: 'Here is the ticket for your reference', type: 'mrkdwn', verbatim: false}, type: 'section', fields: nil, accessory: nil}, {blockId: '/12', type: 'divider'}, {blockId: 'vn9', text: {text: '*<https://freshstatusok2.freshstatusok.com/support/tickets/7|[#INC-7]>* \n' + '\n' + ' *test* ', type: 'mrkdwn', verbatim: false}, type: 'section', fields: nil, accessory: nil}, {blockId: 'qWm', text: { text: 'asdf', type: 'mrkdwn', verbatim: false}, type: 'section', fields: nil, accessory: nil}, {blockId: '6hO', text: nil, type: 'section', fields: [{text: '*:joystick: Status:* Open', type: 'mrkdwn', verbatim: false}, {text: '*:hourglass_flowing_sand: Priority:* Low', type: 'mrkdwn', verbatim: false}, {text: '*:alarm_clock: Due by:* <!date^1644319738^{date_short} {time}|dummy>', type: 'mrkdwn', verbatim: false}], accessory: nil}, {blockId: 'bTBGb', elements: [{confirm: nil, actionId: 'FS_SERVICE_BOT_OCS_TICKET_ACKNOWLEDGE_IN_DM', style: 'primary', text: { emoji: true, text: 'Acknowledge', type: 'plain_text'}, type: 'button', value: '{\"callback_meta\":{\"notification_log_id\":\"test\"},\"ticket_display_id\":7}', url: nil}, {confirm: nil, actionId: 'FS_SERVICE_BOT_OCS_TICKET_RESOLVE_IN_DM', style: 'primary', text: {emoji: true, text: 'Resolve', type: 'plain_text'}, type: 'button', value: '{\"callback_meta\":{\"notification_log_id\":\"test\"},\"ticket_display_id\":7}', url: nil}, {confirm: nil, actionId: 'FS_SERVICE_BOT_OCS_TICKET_ESCALATE_IN_DM', style: 'primary', text: {emoji: true, text: 'Escalate', type: 'plain_text'}, type: 'button', value: '{\"callback_meta\":{\"notification_log_id\":\"test\"},\"ticket_display_id\":7}', url: nil}, {confirm: nil, actionId: 'FS_SERVICE_BOT_OPEN_PRIVATE_NOTE_MODAL_IN_DM', style: 'primary', text: {emoji: true, text: 'Add Private Note', type: 'plain_text'}, type: 'button', value: "{\"ticket_id\": #{ticket.display_id}}", url: nil}], type: 'actions'}], parentUserId: nil, team: 'T0300NN1EEB', xfiles: nil, icons: nil, botLink: nil, replyCount: nil, replies: nil, files: nil, topic: nil, reactions: nil, botProfile: nil, comment: nil, threadTs: nil, user: 'U030FBK1EKU', username: nil, ts: '1644215868.052749'}, token: 'dummy', responseUrl: 'https://hooks.slack.com/actions/T0300NN1EEB/3064554951683/eGivp1OmPmEaQH0lTntcxYJv', view: nil, enterpriseInstall: false, state: {values: {}}, user: {teamId: 'T0300NN1EEB', name: 'ramya.vardhan', id: 'U030CDZHQRK', username: 'ramya.vardhan'},
      actions: [{initialOption: nil, initialConversations: nil, selectedChannel: nil, type: 'button', selectedDate: nil, selectedConversations: nil, initialChannel: nil, selectedConversation: nil, selectedOptions: nil, text: {emoji: true, text: 'Add Private Note', type: 'plain_text'}, placeholder: nil, value: "{\"ticket_id\": #{ticket.display_id}}", actionTs: '1644218936.899194', selectedTime: nil, minQueryLength: nil, selectedUsers: nil, initialConversation: nil, selectedChannels: nil, selectedUser: nil, initialUser: nil, selectedOption: nil, url: nil, initialDate: nil, initialUsers: nil, blockId: 'bTBGb', confirm: nil, initialTime: nil, initialChannels: nil, initialOptions: nil, actionId: 'FS_SERVICE_BOT_OPEN_PRIVATE_NOTE_MODAL_IN_DM'}]},
      action_id: 'FS_SERVICE_BOT_OPEN_PRIVATE_NOTE_MODAL_IN_DM',
      scope: 'DM'},
      channel_type: 'SLACK',
      request_id: '5756c86e-2d4d-4cef-96d7-32237c42ab65',
      version: 'channel',
      id: 'slack'
    }
  end

  context 'when user has private note ticket privilege' do
    it 'returns ticket modal view' do
      @agent.make_current
      allow(@agent).to receive(:privilege?).and_return(true)
      allow_any_instance_of(described_class).to receive(:private_note_privilege?).and_return(true)
      expect(described_class.new(params: params).call.keys).to match_array([:type, :view])
      expect(described_class.new(params: params).call).to eq({
        "type": 'VIEW_UPDATE',
        "view": SlackBlockKitBuilder.new(
          template: :open_private_note_modal,
          params: { ticket: ticket }
        ).render
      })
    end
  end

  context 'when user does not have private note ticket privilege' do
    it 'returns failure view' do
      @agent.make_current
      allow(@agent).to receive(:privilege?).and_return(false)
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
