# frozen_string_literal: true
require 'spec_helper'
require_relative './conversations_expected_payload_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Slack::TicketReply::AddReply do
  include TicketHelper
  include RolesHelper
  include ConversationsExpectedPayloadHelper

  before do
    @agent.make_current
    @ticket = create_ticket(responder_id: @agent.id)
  end

  def params(options = {})
    {"app_users" => [{"role" => 2, "user_id" => 7839866231327265000, "profile" => {"is_oauth_done" => 0, "timezone" => "Asia/Kolkata", "bot" => false, "profile_id" => 7839866231327264000, "name" => "Shireesha Kallamadi", "is_bot" => false, "profile_unique_id" => "shireesha.kallamadi@freshworks.com", "external_user_id" => "U04BW01K9RB"}, "external_user_id" => "7839866231327264288"}], "app_provider" => {"provider_unique_id" => "A01JPL1QGSK", "latest_version" => {"scope" => "channels:history,channels:read,channels:manage,chat:write,commands,groups:history,groups:read,groups:write,links:read,links:write,mpim:read,mpim:history,users:read,users:read.email,im:history,app_mentions:read", "user_scope" => "channels:read,channels:write,chat:write,groups:read,groups:write", "version" => "2"}, "client_id" => "[FILTERED]"}, "client" => {"channel_unique_id" => "T03SWLF734N", "account_id" => 950000038, "account_domain" => "share-sra1.freshttl.com", "account_cname" => "", "app_version" => "2", "org_id" => 514757209381960600, "name" => "sharefreshttl", "owner_application_id" => 3, "application_id" => 15, "channel_id" => 7839866231326599000}, "action_block" => {"payload_type" => "view_submission", "payload" => {"view" => {"submit" => {"emoji" => true, "text" => "Submit", "type" => "plain_text"}, "blocks" => [{"blockId" => "no_recent_conversations", "text" => {"emoji" => true, "text" => ":memo:  No recent conversations have been added to this ticket", "type" => "plain_text"}, "type" => "section", "fields" => nil, "accessory" => nil}, {"blockId" => "reply", "dispatchAction" => false, "hint" => nil, "optional" => false, "label" => {"emoji" => true, "text" => " ", "type" => "plain_text"}, "type" => "input", "element" => {"multiline" => true, "minLength" => nil, "actionId" => "body", "placeholder" => {"emoji" => true, "text" => "Add your reply here", "type" => "plain_text"}, "type" => "plain_text_input", "initialValue" => nil, "maxLength" => nil, "dispatchActionConfig" => {"triggerActionsOn" => ["on_enter_pressed"]}}}, {"blockId" => "chkbox_private_note", "elements" => [{"confirm" => nil, "initialOptions" => nil, "options" => [{"description" => nil, "text" => {"text" => "Add as Private Note", "type" => "mrkdwn", "verbatim" => false}, "value" => "private_note", "url" => nil}], "actionId" => "private_note-action", "type" => "checkboxes"}], "type" => "actions"}], "externalId" => "", "privateMetadata" => "{\"ticket_id\":#{options[:ticket].display_id}}", "type" => "modal", "title" => {"emoji" => true, "text" => "Recent conversations", "type" => "plain_text"}, "clearOnClose" => false, "previousViewId" => nil, "appInstalledTeamId" => "T03SWLF734N", "rootViewId" => "V04DZ3M7XKR", "submitDisabled" => nil, "callbackId" => "FS_SERVICE_BOT_SLACK_ADD_REPLY_OR_NOTE_IN_DM", "teamId" => "T03SWLF734N", "appId" => "A01JPL1QGSK", "notifyOnClose" => false, "id" => "V04DZ3M7XKR", "state" => {"values" => {"chkbox_private_note" => {"private_note-action" => {"selectedTime" => nil, "selectedConversation" => nil, "selectedChannel" => nil, "selectedOptions" => nil, "selectedUsers" => nil, "selectedChannels" => nil, "selectedUser" => nil, "type" => "checkboxes", "selectedDate" => nil, "selectedConversations" => nil, "value" => nil, "selectedOption" => nil}}, "reply" => {"body" => {"selectedTime" => nil, "selectedConversation" => nil, "selectedChannel" => nil, "selectedOptions" => nil, "selectedUsers" => nil, "selectedChannels" => nil, "selectedUser" => nil, "type" => "plain_text_input", "selectedDate" => nil, "selectedConversations" => nil, "value" => options[:note], "selectedOption" => nil}}}}, "botId" => "B03SWLTR33Q", "close" => {"emoji" => true, "text" => "Cancel", "type" => "plain_text"}, "hash" => "1670523962.wJLXNvmO"}, "apiAppId" => "A01JPL1QGSK", "enterprise" => nil, "triggerId" => "4475134114983.3914695241158.53d865693f4b2ec24b865b3363d41a5e", "enterpriseInstall" => false, "team" => {"domain" => "sharefreshttlgroup", "id" => "T03SWLF734N", "enterpriseId" => nil, "enterpriseName" => nil}, "type" => "view_submission", "responseUrls" => nil, "user" => {"teamId" => "T03SWLF734N", "name" => "shireesha.kallamadi", "id" => "U04BW01K9RB", "username" => "shireesha.kallamadi"}, "cleared" => false, "token" => "dummy"}, "action_id" => "FS_SERVICE_BOT_SLACK_ADD_REPLY_OR_NOTE_IN_DM", "scope" => "DM"}, "channel_type" => "SLACK", "request_id" => "b54bad81-992c-42eb-be0c-aa037e5aa8ed", "version" => "channel", "id" => "slack"}.with_indifferent_access
  end

  context 'when current_user is agent and has privilege to add private note' do
    it 'returns add private note added modal' do
      @agent.make_current
      allow(@agent).to receive(:privilege?).and_return(true)
      open_conversation_form = ServiceBot::ExperienceHandler::Slack::TicketReply::AddReply.new(params: params({ticket: @ticket, note: "adding_reply"})).call
      expected_template = open_conversations_with_updated_reply({ticket: @ticket, note: "adding_reply", user_name: ServiceBot::Slack::UserInfo.new(params: { user_email: @agent.email }).call[:user_handle] || User.find_by(id: @agent.id).name})
      expect(open_conversation_form).to eq(expected_template)
    end
  end

  context 'when required params are not sent' do
    context 'when user sends an empty note' do
      it 'opens the conversation form with an error message' do
        open_conversation_form = ServiceBot::ExperienceHandler::Slack::TicketReply::AddReply.new(params: params({ticket: @ticket})).call
        expected_template = open_conversation_form_with_error_message({ticket: @ticket, message: I18n.t('answer_bot.ticket_reply_err')})
        expect(open_conversation_form).to eq(expected_template)
      end
    end
  end

  context 'when user does not have privilege' do
    it 'opens the conversation form with an error message' do
      agent_role = create_role({name: "view_contracts", privilege_list: %w(view_admin) })
      @new_agent = add_test_agent(@account, {role: agent_role.id})
      @new_agent.make_current
      open_conversation_form = ServiceBot::ExperienceHandler::Slack::TicketReply::AddReply.new(params: params({ticket: @ticket, note: "adding_reply"})).call
      expected_template = open_conversation_form_with_access_denied_error_message({message:  I18n.t('integrations.slack_template.ticket.no_access')})
      expect(open_conversation_form).to eq(expected_template)
    end
  end

end
