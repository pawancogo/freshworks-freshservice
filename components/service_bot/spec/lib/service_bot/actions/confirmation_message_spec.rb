# frozen_string_literal: true

require 'spec_helper'
require_relative './confirmation_message_expected_payload_helper.rb'
RSpec.describe ServiceBot::Actions::ConfirmationMessage do
  include TicketHelper
  include Itil::ApprovalHelper
  include ConfirmationMessageExpectedPayloadHelper
  include Catalog::ItemHelper

  let(:obj) { described_class }

  before_all do
    @account.main_portal_from_cache.make_current
  end

  before do
    @requester = add_new_user(@account, { active: true })
  end

  def payload(ticket)
    { "app_users" => [{ "role" => 1, "user_id" => 7839866231326643084, "profile" => { "is_oauth_done" => 1, "timezone" => "Asia/Kolkata", "bot" => false, "profile_id" => 7839866231326643004, "name" => "gnanasuriyan.gnanaoli", "is_bot" => false, "profile_unique_id" => "sample@freshservice.com", "external_user_id" => "U029VB1PUSF" } }], "client" => { "channel_unique_id" => "T029NCQJDAA", "account_id" => 1, "account_domain" => "surya-servicebot-staging-aug-2.freshmrr.com", "account_cname" => "", "org_id" => 342181577263614195, "name" => "surya-freshmrr-service-bot-staging", "owner_application_id" => 3, "channel_id" => 7839866231326566167, "application_id" => 15 }, "action_block" => { "payload_type" => "block_actions", "payload" => { "container" => { "ephemeral" => false, "attachmentId" => nil, "text" => nil, "type" => "message", "messageTs" => "1629101975.001800", "app_unfurl" => false, "channelId" => "D029V5WR1AN" }, "apiAppId" => "A01JPL1QGSK", "enterprise" => nil, "triggerId" => "2368933637543.2328432625350.f4d2ffa0683fee38559c4bc5a0670799", "channel" => { "name" => "directmessage", "id" => "D029V5WR1AN" }, "team" => { "domain" => "suryafreshmrr-gvh1315", "id" => "T029NCQJDAA", "enterpriseId" => nil, "enterpriseName" => nil }, "type" => "block_actions", "message" => { "itemType" => nil, "attachments" => nil, "unfurlLinks" => false, "replyUsersCount" => nil, "hidden" => false, "upload" => false, "purpose" => nil, "channel" => nil, "replyUsers" => nil, "type" => "message", "displayAsBot" => false, "lastRead" => nil, "subscribed" => false, "file" => nil, "starred" => false, "subtype" => nil, "clientMsgId" => nil, "threadBroadcast" => false, "intro" => false, "pinnedTo" => nil, "root" => nil, "latestReply" => nil, "inviter" => nil, "text" => "This content can't be displayed.", "botId" => "B029EE5122K", "locked" => false, "wibblr" => false, "unfurlMedia" => false, "item" => nil, "edited" => nil, "blocks" => [{ "blockId" => "=fn", "text" => { "text" => "*Was this helpful?*", "type" => "mrkdwn", "verbatim" => false }, "type" => "section", "fields" => nil, "accessory" => nil }, { "blockId" => "dgV", "elements" => [{ "confirm" => nil, "actionId" => "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO", "style" => "danger", "text" => { "emoji" => true, "text" => ":thumbsdown: No", "type" => "plain_text" }, "type" => "button", "value" => "{\"action_id\":\"FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO\",\"group_id\":7839866231326582371,\"parent_thread_id\":\"1629101973.002100\",\"trace_id\":\"68f8e2a1-f6ad-4300-990c-02aafdeb9285\",\"query_text\":\" printer issues\"}", "url" => nil }, { "confirm" => nil, "actionId" => "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES", "style" => "primary", "text" => { "emoji" => true, "text" => ":thumbsup: Yes", "type" => "plain_text" }, "type" => "button", "value" => "{\"group_id\":7839866231326582371,\"parent_thread_id\":\"1629101973.002100\",\"trace_id\":\"68f8e2a1-f6ad-4300-990c-02aafdeb9285\",\"query_text\":\" printer issues\"}", "url" => nil }], "type" => "actions" }], "parentUserId" => nil, "team" => "T029NCQJDAA", "xfiles" => nil, "icons" => nil, "botLink" => nil, "replyCount" => nil, "replies" => nil, "files" => nil, "topic" => nil, "reactions" => nil, "botProfile" => nil, "comment" => nil, "threadTs" => nil, "user" => "U02AJQXTMPA", "username" => nil, "ts" => "1629101975.001800" }, "token" => "dummy", "responseUrl" => "https://hooks.slack.com/actions/T029NCQJDAA/2383861933587/ydTBSEoMCqxL3wfu7pFg2TQZ", "view" => nil, "enterpriseInstall" => false, "state" => { "values" => {} }, "user" => { "teamId" => "T029NCQJDAA", "name" => "gnanasuriyan.gnanaoli", "id" => "U029VB1PUSF", "username" => "gnanasuriyan.gnanaoli" }, "actions" => [{ "initialOption" => nil, "initialConversations" => nil, "selectedChannel" => nil, "type" => "button", "selectedDate" => nil, "selectedConversations" => nil, "initialChannel" => nil, "selectedConversation" => nil, "selectedOptions" => nil, "text" => { "emoji" => true, "text" => ":thumbsup: Yes", "type" => "plain_text" }, "placeholder" => nil, "value" => "{\"group_id\":7839866231326582371,\"parent_thread_id\":\"1629101973.002100\",\"trace_id\":\"68f8e2a1-f6ad-4300-990c-02aafdeb9285\",\"query_text\":\" printer issues\"}", "actionTs" => "1629102035.143435", "selectedTime" => nil, "minQueryLength" => nil, "selectedUsers" => nil, "initialConversation" => nil, "selectedChannels" => nil, "selectedUser" => nil, "initialUser" => nil, "selectedOption" => nil, "url" => nil, "initialDate" => nil, "initialUsers" => nil, "blockId" => "dgV", "confirm" => nil, "initialTime" => nil, "initialChannels" => nil, "initialOptions" => nil, "actionId" => "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES" }] }, "action_id" => "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES", "scope" => "DM" }, "channel_type" => "SLACK", "request_id" => "a24ec292-8808-4939-b3c4-bd08317d21f6", "version" => "channel", "id" => "slack", "format" => "json", "controller" => "channel/service_bot/experience", "action" => "create", "experience" => { "app_users" => [{ "role" => 1, "user_id" => 7839866231326643084, "profile" => { "is_oauth_done" => 1, "timezone" => "Asia/Kolkata", "bot" => false, "profile_id" => 7839866231326643004, "name" => "gnanasuriyan.gnanaoli", "is_bot" => false, "profile_unique_id" => "sample@freshservice.com", "external_user_id" => "U029VB1PUSF" } }], "client" => { "channel_unique_id" => "T029NCQJDAA", "account_id" => 1, "account_domain" => "surya-servicebot-staging-aug-2.freshmrr.com", "account_cname" => "", "org_id" => 342181577263614195, "name" => "surya-freshmrr-service-bot-staging", "owner_application_id" => 3, "channel_id" => 7839866231326566167, "application_id" => 15 }, "action_block" => { "payload_type" => "block_actions", "payload" => { "container" => { "ephemeral" => false, "attachmentId" => nil, "text" => nil, "type" => "message", "messageTs" => "1629101975.001800", "app_unfurl" => false, "channelId" => "D029V5WR1AN" }, "apiAppId" => "A01JPL1QGSK", "enterprise" => nil, "triggerId" => "2368933637543.2328432625350.f4d2ffa0683fee38559c4bc5a0670799", "channel" => { "name" => "directmessage", "id" => "D029V5WR1AN" }, "team" => { "domain" => "suryafreshmrr-gvh1315", "id" => "T029NCQJDAA", "enterpriseId" => nil, "enterpriseName" => nil }, "type" => "block_actions", "message" => { "itemType" => nil, "attachments" => nil, "unfurlLinks" => false, "replyUsersCount" => nil, "hidden" => false, "upload" => false, "purpose" => nil, "channel" => nil, "replyUsers" => nil, "type" => "message", "displayAsBot" => false, "lastRead" => nil, "subscribed" => false, "file" => nil, "starred" => false, "subtype" => nil, "clientMsgId" => nil, "threadBroadcast" => false, "intro" => false, "pinnedTo" => nil, "root" => nil, "latestReply" => nil, "inviter" => nil, "text" => "This content can't be displayed.", "botId" => "B029EE5122K", "locked" => false, "wibblr" => false, "unfurlMedia" => false, "item" => nil, "edited" => nil, "blocks" => [{ "blockId" => "=fn", "text" => { "text" => "*Was this helpful?*", "type" => "mrkdwn", "verbatim" => false }, "type" => "section", "fields" => nil, "accessory" => nil }, { "blockId" => "dgV", "elements" => [{ "confirm" => nil, "actionId" => "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO", "style" => "danger", "text" => { "emoji" => true, "text" => ":thumbsdown: No", "type" => "plain_text" }, "type" => "button", "value" => "{\"action_id\":\"FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO\",\"group_id\":7839866231326582371,\"parent_thread_id\":\"1629101973.002100\",\"trace_id\":\"68f8e2a1-f6ad-4300-990c-02aafdeb9285\",\"query_text\":\" printer issues\"}", "url" => nil }, { "confirm" => nil, "actionId" => "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES", "style" => "primary", "text" => { "emoji" => true, "text" => ":thumbsup: Yes", "type" => "plain_text" }, "type" => "button", "value" => "{\"group_id\":7839866231326582371,\"parent_thread_id\":\"1629101973.002100\",\"trace_id\":\"68f8e2a1-f6ad-4300-990c-02aafdeb9285\",\"query_text\":\" printer issues\"}", "url" => nil }], "type" => "actions" }], "parentUserId" => nil, "team" => "T029NCQJDAA", "xfiles" => nil, "icons" => nil, "botLink" => nil, "replyCount" => nil, "replies" => nil, "files" => nil, "topic" => nil, "reactions" => nil, "botProfile" => nil, "comment" => nil, "threadTs" => nil, "user" => "U02AJQXTMPA", "username" => nil, "ts" => "1629101975.001800" }, "token" => "dummy", "responseUrl" => "https://hooks.slack.com/actions/T029NCQJDAA/2383861933587/ydTBSEoMCqxL3wfu7pFg2TQZ", "view" => nil, "enterpriseInstall" => false, "state" => { "values" => {} }, "user" => { "teamId" => "T029NCQJDAA", "name" => "gnanasuriyan.gnanaoli", "id" => "U029VB1PUSF", "username" => "gnanasuriyan.gnanaoli" }, "actions" => [{ "initialOption" => nil, "initialConversations" => nil, "selectedChannel" => nil, "type" => "button", "selectedDate" => nil, "selectedConversations" => nil, "initialChannel" => nil, "selectedConversation" => nil, "selectedOptions" => nil, "text" => { "emoji" => true, "text" => ":thumbsup: Yes", "type" => "plain_text" }, "placeholder" => nil, "value" => "{\"group_id\":7839866231326582371,\"parent_thread_id\":\"1629101973.002100\",\"trace_id\":\"68f8e2a1-f6ad-4300-990c-02aafdeb9285\",\"query_text\":\" printer issues\"}", "actionTs" => "1629102035.143435", "selectedTime" => nil, "minQueryLength" => nil, "selectedUsers" => nil, "initialConversation" => nil, "selectedChannels" => nil, "selectedUser" => nil, "initialUser" => nil, "selectedOption" => nil, "url" => nil, "initialDate" => nil, "initialUsers" => nil, "blockId" => "dgV", "confirm" => nil, "initialTime" => nil, "initialChannels" => nil, "initialOptions" => nil, "actionId" => "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES" }] }, "action_id" => "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES", "scope" => "DM" }, "channel_type" => "SLACK", "request_id" => "a24ec292-8808-4939-b3c4-bd08317d21f6", "version" => "channel", "id" => "slack" }, "user_email" => "sample@freshservice.com", "ticket_id" => ticket.display_id }.with_indifferent_access
  end

  it 'calls confirmation message api' do
    @requester.make_current
    ticket = create_ticket
    # stub
    allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:call).and_return('success')
    allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return('success')
    # stub

    expect(obj.new(payload: payload(ticket)).call).to eq('success')
  end

  describe '#ticket created confirmation notification' do
    context 'when user has ticket reply access' do
      it 'sends ticket confirmation notification with reply button' do
        @requester.make_current
        ticket = create_ticket({ status: 2, requester_id: @requester.id })
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once

        ticket_confirmation = obj.new(payload: { ticket_id: ticket.display_id, user_email: @requester.email })
        ticket_confirmation.call
        message_payload = ticket_confirmation.send(:dm_confirmation_payload)
        expect(message_payload).to eq(expected_payload(params: { payload_type: 'default', ticket: ticket }))
      end
    end

    context 'when user doesnt have reply access' do
      it 'sends notification without reply button' do
        @requester.make_current
        ticket = create_ticket({ status: 2, requester_id: @requester.id })
        allow_any_instance_of(ServiceBot::Actions::ButtonsHelper).to receive(:reply_access?).and_return(false)
        ticket_confirmation = obj.new(payload: { ticket_id: ticket.display_id, user_email: @requester.email })
        message_payload = ticket_confirmation.send(:dm_confirmation_payload)
        expect(message_payload).to eq(expected_payload_without_reply_button(params: { ticket: ticket }))
      end
    end

    context 'when ticket has approval' do
      it 'sends notification with approval status button' do
        @agent.make_current
        allow_any_instance_of(ServiceBot::Actions::ButtonsHelper).to receive(:reply_access?).and_return(false)
        allow_any_instance_of(ServiceBot::Actions::ButtonsHelper).to receive(:private_note_access?).and_return(false)
        ticket = create_ticket({ ticket_type: 'Service Request', status: 2, requester_id: @requester.id })
        create_service_request_approval(approvable: ticket, member_id: add_new_user(@account).id)
        ticket_confirmation = obj.new(payload: { ticket_id: ticket.display_id, user_email: @agent.email })
        message_payload = ticket_confirmation.send(:dm_confirmation_payload)
        expect(message_payload).to eq(expected_payload_with_approval_status_button(params: { ticket: ticket }))
      end
    end

    context 'when ticket has requested items' do
      it 'sends notification with requested items button' do
        category = create_service_category
        item = create_service_item(category.id)
        allow_any_instance_of(ServiceBot::Actions::ButtonsHelper).to receive(:reply_access?).and_return(false)
        allow_any_instance_of(ServiceBot::Actions::ButtonsHelper).to receive(:private_note_access?).and_return(false)
        icon_url = 'https://assets1.freshpo.com/assets/cdn-ignored/sprites/service-catalog/services-default-acf61fdd9817cb731e8c2c5c7ebe6927e51be5f1a2b1f8a0182adabd98a28a60.png'
        allow_any_instance_of(Catalog::Item).to receive(:icon_url).and_return(icon_url)
        ticket = create_ticket({ ticket_type: 'Service Request', status: 2, requester_id: @requester.id })
        create_catalog_requested_item(ticket.id, item.id, 1)
        @agent.make_current
        ticket_confirmation = obj.new(payload: { ticket_id: ticket.display_id, user_email: @agent.email })
        message_payload = ticket_confirmation.send(:dm_confirmation_payload)
        expect(message_payload).to eq(expected_payload_with_requested_items_button(params: { ticket: ticket }))
      end
    end
  end
end
