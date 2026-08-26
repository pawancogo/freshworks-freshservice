# frozen_string_literal: true

require 'spec_helper'
require_relative './conversations_expected_payload_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Slack::TicketReply::OpenModal do
  include ActiveSupport::Testing::TimeHelpers
  include TicketHelper
  include NoteHelper
  include RolesHelper
  include ConversationsExpectedPayloadHelper

  before do
    @agent.make_current
    @ticket = create_ticket
  end

  def params(ticket)
    {
      "app_users" => [{
        "role" => 1,
        "user_id" => 7839866231326643084,
        "profile" => {
          "is_oauth_done" => 1, "timezone" => "Asia/Kolkata", "bot" => false, "profile_id" => 7839866231326643004, "name" => "gnanasuriyan.gnanaoli", "is_bot" => false, "profile_unique_id" => "sample@freshservice.com", "external_user_id" => "U029VB1PUSF"
        }
      }], "client" => {
        "channel_unique_id" => "T029NCQJDAA", "account_id" => 1, "account_domain" => "surya-servicebot-staging-aug-2.freshmrr.com", "account_cname" => "", "org_id" => 342181577263614195, "name" => "surya-freshmrr-service-bot-staging", "owner_application_id" => 3, "channel_id" => 7839866231326566167, "application_id" => 15
      }, "action_block" => {
        "payload_type" => "block_actions", "payload" => {
          "container" => {
            "ephemeral" => false, "attachmentId" => nil, "text" => nil, "type" => "message", "messageTs" => "1629192407.003100", "app_unfurl" => false, "channelId" => "D029V5WR1AN"
          }, "apiAppId" => "A01JPL1QGSK", "enterprise" => nil, "triggerId" => "2411968173296.2328432625350.766148af8bb5c4da7ce4dc74393dbb46", "channel" => {
            "name" => "directmessage", "id" => "D029V5WR1AN"
          }, "team" => {
            "domain" => "suryafreshmrr-gvh1315", "id" => "T029NCQJDAA", "enterpriseId" => nil, "enterpriseName" => nil
          }, "type" => "block_actions", "message" => {
            "itemType" => nil, "attachments" => nil, "unfurlLinks" => false, "replyUsersCount" => nil, "hidden" => false, "upload" => false, "purpose" => nil, "channel" => nil, "replyUsers" => nil, "type" => "message", "displayAsBot" => false, "lastRead" => nil, "subscribed" => false, "file" => nil, "starred" => false, "subtype" => nil, "clientMsgId" => nil, "threadBroadcast" => false, "intro" => false, "pinnedTo" => nil, "root" => nil, "latestReply" => nil, "inviter" => nil, "text" => "This content can't be displayed.", "botId" => "B029EE5122K", "locked" => false, "wibblr" => false, "unfurlMedia" => false, "item" => nil, "edited" => nil, "blocks" => [{
              "blockId" => "l1r+K",
              "text" => {
                "text" => "Here's the ticket for your reference", "type" => "mrkdwn", "verbatim" => false
              },
              "type" => "section",
              "fields" => nil,
              "accessory" => nil
            }, {
              "blockId" => "J7nN",
              "type" => "divider"
            }, {
              "blockId" => "mjVo",
              "text" => {
                "text" => "*<https://surya-servicebot-staging-aug-2.freshmrr.com/support/tickets/28|[#INC-28]>* \n\n *test* ", "type" => "mrkdwn", "verbatim" => false
              },
              "type" => "section",
              "fields" => nil,
              "accessory" => nil
            }, {
              "blockId" => "dPD",
              "text" => nil,
              "type" => "section",
              "fields" => [{
                "text" => "*:joystick: Status:* Open",
                "type" => "mrkdwn",
                "verbatim" => false
              }, {
                "text" => "*:hourglass_flowing_sand: Priority:* Urgent",
                "type" => "mrkdwn",
                "verbatim" => false
              }, {
                "text" => "*:alarm_clock: Due by:* <!date^1629260806^{date_short} {time}|dummy>",
                "type" => "mrkdwn",
                "verbatim" => false
              }],
              "accessory" => nil
            }, {
              "blockId" => "BEAsT",
              "elements" => [{
                "confirm" => nil,
                "actionId" => "FS_SERVICE_BOT_OPEN_REPLY_MODAL_IN_DM",
                "style" => "primary",
                "text" => {
                  "emoji" => true, "text" => "Reply", "type" => "plain_text"
                },
                "type" => "button",
                "value" => { ticket_id: ticket.display_id }.to_json,  #  "{\"ticket_id\":28}",
                "url" => nil
              }],
              "type" => "actions"
            }], "parentUserId" => nil, "team" => "T029NCQJDAA", "xfiles" => nil, "icons" => nil, "botLink" => nil, "replyCount" => nil, "replies" => nil, "files" => nil, "topic" => nil, "reactions" => nil, "botProfile" => nil, "comment" => nil, "threadTs" => nil, "user" => "U02AJQXTMPA", "username" => nil, "ts" => "1629192407.003100"
          }, "token" => "dummy", "responseUrl" => "https://hooks.slack.com/actions/T029NCQJDAA/2394538111604/SdifHGYLKvoSE7n0vvL7XnO2", "view" => nil, "enterpriseInstall" => false, "state" => {
            "values" => {}
          }, "user" => {
            "teamId" => "T029NCQJDAA", "name" => "gnanasuriyan.gnanaoli", "id" => "U029VB1PUSF", "username" => "gnanasuriyan.gnanaoli"
          }, "actions" => [{
            "initialOption" => nil,
            "initialConversations" => nil,
            "selectedChannel" => nil,
            "type" => "button",
            "selectedDate" => nil,
            "selectedConversations" => nil,
            "initialChannel" => nil,
            "selectedConversation" => nil,
            "selectedOptions" => nil,
            "text" => {
              "emoji" => true, "text" => "Reply", "type" => "plain_text"
            },
            "placeholder" => nil,
            "value" => { ticket_id: ticket.display_id }.to_json,  #  "{\"ticket_id\":28}",
            "actionTs" => "1629192463.810350",
            "selectedTime" => nil,
            "minQueryLength" => nil,
            "selectedUsers" => nil,
            "initialConversation" => nil,
            "selectedChannels" => nil,
            "selectedUser" => nil,
            "initialUser" => nil,
            "selectedOption" => nil,
            "url" => nil,
            "initialDate" => nil,
            "initialUsers" => nil,
            "blockId" => "BEAsT",
            "confirm" => nil,
            "initialTime" => nil,
            "initialChannels" => nil,
            "initialOptions" => nil,
            "actionId" => "FS_SERVICE_BOT_OPEN_REPLY_MODAL_IN_DM"
          }]
        }, "action_id" => "FS_SERVICE_BOT_OPEN_REPLY_MODAL_IN_DM", "scope" => "DM"
      }, "channel_type" => "SLACK", "request_id" => "abe0d2f7-c1c5-47a8-a28f-25cf9d22b54a", "version" => "channel", "id" => "slack"
    }.with_indifferent_access
  end
  # rubocop:enable Style/StringLiterals, Layout/SpaceAroundOperators, Metrics/MethodLength

  describe '#call' do
    context 'when conversations are present to the given ticket id' do
      it 'opens open conversation form template' do
        travel_to Time.zone.parse('2025-04-06 16:22:00') do
          note1 = create_note({source: 2, ticket_id: @ticket.id, user_id: @agent.id, body: 'note 1'})
          note2 = create_note({source: 2, ticket_id: @ticket.id, user_id: @agent.id, body: 'note 2'})
          open_conversation_form = ServiceBot::ExperienceHandler::Slack::TicketReply::OpenModal.new(params: params(@ticket)).call
          expected_template = conversation_output({ticket: @ticket, note1: note1, note2: note2, user_name: ServiceBot::Slack::UserInfo.new(params: { user_email: @agent.email }).call[:user_handle] || User.find_by(id: @agent.id).name})
          expect(open_conversation_form).to eq(expected_template)
        end
      end
    end
  end

  context 'when conversations are not present to the given ticket id' do
    it 'opens no recent conversation from template' do
      open_conversation_form = ServiceBot::ExperienceHandler::Slack::TicketReply::OpenModal.new(params: params(@ticket)).call
      expected_template = no_recent_conversation_output({ticket: @ticket})
      expect(open_conversation_form).to eq(expected_template)
    end
  end

  context 'when conversations are not present to the given ticket id' do
    it 'opens no recent conversation from template' do
      agent_role = create_role({name: "view_contracts", privilege_list: %w(view_admin) })
      @new_agent = add_test_agent(@account, {role: agent_role.id})
      @new_agent.make_current
      open_conversation_form = ServiceBot::ExperienceHandler::Slack::TicketReply::OpenModal.new(params: params(@ticket)).call
      expected_template = error_view_output
      expect(open_conversation_form).to eq(expected_template)
    end
  end
end
