# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::ExperienceHandler::Slack::SolutionSuggestionsFeedback::DmScope::Yes do

  def context_switch_params(options = {})
    { "app_users" => [{ "role" => 1, "user_id" => 7839866231326643084, "profile" => { "is_oauth_done" => 1, "timezone" => "Asia/Kolkata", "bot" => false, "profile_id" => 7839866231326643004, "name" => "gnanasuriyan.gnanaoli", "is_bot" => false, "profile_unique_id" => "sample@freshservice.com", "external_user_id" => "U029VB1PUSF" } }], "client" => { "channel_unique_id" => "T029NCQJDAA", "account_id" => 1, "account_domain" => "surya-servicebot-staging-aug-2.freshmrr.com", "account_cname" => "", "org_id" => 342181577263614195, "name" => "surya-freshmrr-service-bot-staging", "owner_application_id" => 3, "channel_id" => 7839866231326566167, "application_id" => 15 }, "action_block" => { "payload_type" => "block_actions", "payload" => { "container" => { "ephemeral" => false, "attachmentId" => nil, "text" => nil, "type" => "message", "messageTs" => "1629101975.001800", "app_unfurl" => false, "channelId" => "D029V5WR1AN" }, "apiAppId" => "A01JPL1QGSK", "enterprise" => nil, "triggerId" => "2368933637543.2328432625350.f4d2ffa0683fee38559c4bc5a0670799", "channel" => { "name" => "directmessage", "id" => "D029V5WR1AN" }, "team" => { "domain" => "suryafreshmrr-gvh1315", "id" => "T029NCQJDAA", "enterpriseId" => nil, "enterpriseName" => nil }, "type" => "block_actions", "message" => { "itemType" => nil, "attachments" => nil, "unfurlLinks" => false, "replyUsersCount" => nil, "hidden" => false, "upload" => false, "purpose" => nil, "channel" => nil, "replyUsers" => nil, "type" => "message", "displayAsBot" => false, "lastRead" => nil, "subscribed" => false, "file" => nil, "starred" => false, "subtype" => nil, "clientMsgId" => nil, "threadBroadcast" => false, "intro" => false, "pinnedTo" => nil, "root" => nil, "latestReply" => nil, "inviter" => nil, "text" => "This content can't be displayed.", "botId" => "B029EE5122K", "locked" => false, "wibblr" => false, "unfurlMedia" => false, "item" => nil, "edited" => nil, "blocks" => [{ "blockId" => "=fn", "text" => { "text" => "*Was this helpful?*", "type" => "mrkdwn", "verbatim" => false }, "type" => "section", "fields" => nil, "accessory" => nil }, { "blockId" => "dgV", "elements" => [{ "confirm" => nil, "actionId" => "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO", "style" => "danger", "text" => { "emoji" => true, "text" => ":thumbsdown: No", "type" => "plain_text" }, "type" => "button", "value" => "{\"action_id\":\"FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO\",\"group_id\":7839866231326582371,\"parent_thread_id\":\"1629101973.002100\",\"trace_id\":\"68f8e2a1-f6ad-4300-990c-02aafdeb9285\",\"query_text\":\" printer issues\"  }", "url" => nil }, { "confirm" => nil, "actionId" => "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES", "style" => "primary", "text" => { "emoji" => true, "text" => ":thumbsup: Yes", "type" => "plain_text" }, "type" => "button", "value" => "{\"group_id\":7839866231326582371,\"parent_thread_id\":\"1629101973.002100\",\"trace_id\":\"68f8e2a1-f6ad-4300-990c-02aafdeb9285\",\"query_text\":\" printer issues\"}", "url" => nil }], "type" => "actions" }], "parentUserId" => nil, "team" => "T029NCQJDAA", "xfiles" => nil, "icons" => nil, "botLink" => nil, "replyCount" => nil, "replies" => nil, "files" => nil, "topic" => nil, "reactions" => nil, "botProfile" => nil, "comment" => nil, "threadTs" => nil, "user" => "U02AJQXTMPA", "username" => nil, "ts" => "1629101975.001800" }, "token" => "dummy", "responseUrl" => "https://hooks.slack.com/actions/T029NCQJDAA/2383861933587/ydTBSEoMCqxL3wfu7pFg2TQZ", "view" => nil, "enterpriseInstall" => false, "state" => { "values" => {} }, "user" => { "teamId" => "T029NCQJDAA", "name" => "gnanasuriyan.gnanaoli", "id" => "U029VB1PUSF", "username" => "gnanasuriyan.gnanaoli" }, "actions" => [{ "initialOption" => nil, "initialConversations" => nil, "selectedChannel" => nil, "type" => "button", "selectedDate" => nil, "selectedConversations" => nil, "initialChannel" => nil, "selectedConversation" => nil, "selectedOptions" => nil, "text" => { "emoji" => true, "text" => ":thumbsup: Yes", "type" => "plain_text" }, "placeholder" => nil, "value" => "{\"group_id\":7839866231326582371,\"parent_thread_id\":\"1629101973.002100\",\"trace_id\":\"68f8e2a1-f6ad-4300-990c-02aafdeb9285\",\"query_text\":\" printer issues\",\"ext_channel_id\":\"#{options[:ext_channel_id]}\"}", "actionTs" => "1629102035.143435", "selectedTime" => nil, "minQueryLength" => nil, "selectedUsers" => nil, "initialConversation" => nil, "selectedChannels" => nil, "selectedUser" => nil, "initialUser" => nil, "selectedOption" => nil, "url" => nil, "initialDate" => nil, "initialUsers" => nil, "blockId" => "dgV", "confirm" => nil, "initialTime" => nil, "initialChannels" => nil, "initialOptions" => nil, "actionId" => "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES" }] }, "action_id" => "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES", "scope" => "DM" }, "channel_type" => "SLACK", "request_id" => "a24ec292-8808-4939-b3c4-bd08317d21f6" }
  end

  def dm_params
    { "app_users" => [{ "role" => 1, "user_id" => 7839866231326643084, "profile" => { "is_oauth_done" => 1, "timezone" => "Asia/Kolkata", "bot" => false, "profile_id" => 7839866231326643004, "name" => "gnanasuriyan.gnanaoli", "is_bot" => false, "profile_unique_id" => "sample@freshservice.com", "external_user_id" => "U029VB1PUSF" } }], "client" => { "channel_unique_id" => "T029NCQJDAA", "account_id" => 1, "account_domain" => "surya-servicebot-staging-aug-2.freshmrr.com", "account_cname" => "", "org_id" => 342181577263614195, "name" => "surya-freshmrr-service-bot-staging", "owner_application_id" => 3, "channel_id" => 7839866231326566167, "application_id" => 15 }, "action_block" => { "payload_type" => "block_actions", "payload" => { "container" => { "ephemeral" => false, "attachmentId" => nil, "text" => nil, "type" => "message", "messageTs" => "1629101975.001800", "app_unfurl" => false, "channelId" => "D029V5WR1AN" }, "apiAppId" => "A01JPL1QGSK", "enterprise" => nil, "triggerId" => "2368933637543.2328432625350.f4d2ffa0683fee38559c4bc5a0670799", "channel" => { "name" => "directmessage", "id" => "D029V5WR1AN" }, "team" => { "domain" => "suryafreshmrr-gvh1315", "id" => "T029NCQJDAA", "enterpriseId" => nil, "enterpriseName" => nil }, "type" => "block_actions", "message" => { "itemType" => nil, "attachments" => nil, "unfurlLinks" => false, "replyUsersCount" => nil, "hidden" => false, "upload" => false, "purpose" => nil, "channel" => nil, "replyUsers" => nil, "type" => "message", "displayAsBot" => false, "lastRead" => nil, "subscribed" => false, "file" => nil, "starred" => false, "subtype" => nil, "clientMsgId" => nil, "threadBroadcast" => false, "intro" => false, "pinnedTo" => nil, "root" => nil, "latestReply" => nil, "inviter" => nil, "text" => "This content can't be displayed.", "botId" => "B029EE5122K", "locked" => false, "wibblr" => false, "unfurlMedia" => false, "item" => nil, "edited" => nil, "blocks" => [{ "blockId" => "=fn", "text" => { "text" => "*Was this helpful?*", "type" => "mrkdwn", "verbatim" => false }, "type" => "section", "fields" => nil, "accessory" => nil }, { "blockId" => "dgV", "elements" => [{ "confirm" => nil, "actionId" => "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO", "style" => "danger", "text" => { "emoji" => true, "text" => ":thumbsdown: No", "type" => "plain_text" }, "type" => "button", "value" => "{\"action_id\":\"FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO\",\"group_id\":7839866231326582371,\"parent_thread_id\":\"1629101973.002100\",\"trace_id\":\"68f8e2a1-f6ad-4300-990c-02aafdeb9285\",\"query_text\":\" printer issues\"}", "url" => nil }, { "confirm" => nil, "actionId" => "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES", "style" => "primary", "text" => { "emoji" => true, "text" => ":thumbsup: Yes", "type" => "plain_text" }, "type" => "button", "value" => "{\"group_id\":7839866231326582371,\"trace_id\":\"68f8e2a1-f6ad-4300-990c-02aafdeb9285\",\"query_text\":\" printer issues\"}", "url" => nil }], "type" => "actions" }], "parentUserId" => nil, "team" => "T029NCQJDAA", "xfiles" => nil, "icons" => nil, "botLink" => nil, "replyCount" => nil, "replies" => nil, "files" => nil, "topic" => nil, "reactions" => nil, "botProfile" => nil, "comment" => nil, "threadTs" => nil, "user" => "U02AJQXTMPA", "username" => nil, "ts" => "1629101975.001800" }, "token" => "dummy", "responseUrl" => "https://hooks.slack.com/actions/T029NCQJDAA/2383861933587/ydTBSEoMCqxL3wfu7pFg2TQZ", "view" => nil, "enterpriseInstall" => false, "state" => { "values" => {} }, "user" => { "teamId" => "T029NCQJDAA", "name" => "gnanasuriyan.gnanaoli", "id" => "U029VB1PUSF", "username" => "gnanasuriyan.gnanaoli" }, "actions" => [{ "initialOption" => nil, "initialConversations" => nil, "selectedChannel" => nil, "type" => "button", "selectedDate" => nil, "selectedConversations" => nil, "initialChannel" => nil, "selectedConversation" => nil, "selectedOptions" => nil, "text" => { "emoji" => true, "text" => ":thumbsup: Yes", "type" => "plain_text" }, "placeholder" => nil, "value" => "{\"group_id\":7839866231326582371,\"trace_id\":\"68f8e2a1-f6ad-4300-990c-02aafdeb9285\",\"query_text\":\" printer issues\"}", "actionTs" => "1629102035.143435", "selectedTime" => nil, "minQueryLength" => nil, "selectedUsers" => nil, "initialConversation" => nil, "selectedChannels" => nil, "selectedUser" => nil, "initialUser" => nil, "selectedOption" => nil, "url" => nil, "initialDate" => nil, "initialUsers" => nil, "blockId" => "dgV", "confirm" => nil, "initialTime" => nil, "initialChannels" => nil, "initialOptions" => nil, "actionId" => "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES" }] }, "action_id" => "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES", "scope" => "DM" }, "channel_type" => "SLACK", "request_id" => "a24ec292-8808-4939-b3c4-bd08317d21f6" }
  end

  def expected_delete_payload
    { channel_id: 7839866231326566167, slack_response_url: "https://hooks.slack.com/actions/T029NCQJDAA/2383861933587/ydTBSEoMCqxL3wfu7pFg2TQZ", is_markdown: false, body: { delete_original: true } }
  end

  def expected_update_payload
    { channel_id: 7839866231326566167, slack_response_url: "https://hooks.slack.com/actions/T029NCQJDAA/2383861933587/ydTBSEoMCqxL3wfu7pFg2TQZ", is_markdown: false, body: { :replace_original => true, "text" => I18n.t('answer_bot.templates.thanks_for_feedback_msg'), "blocks" => [{ "type" => "divider" }, { "type" => "section", "text" => { "type" => "mrkdwn", "text" => I18n.t('answer_bot.templates.thanks_for_feedback_msg')} }] } }
  end

  def expected_feedback_payload
    { is_markdown: false, body: { "SLACK" => { "text" => I18n.t('answer_bot.templates.thanks_for_feedback_msg'), "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => I18n.t('answer_bot.templates.thanks_for_feedback_msg') } }] } }, realm: "slack", realm_thread_id: "1629101973.002100", realm_workspace_id: "T029NCQJDAA", reference_id: nil, group_id: 7839866231326582371 }
  end

  it 'Calls hooks api to update feedback buttons with was helpful message' do
    allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(double('FreshconnectProxy', status: 200, body: {}))
    expect(ServiceBot::Actions::SlackHooks).to receive(:new).with(payload: expected_update_payload).and_return(double('SlackHooks', call: 'success'))
    ServiceBot::ExperienceHandler::Slack::SolutionSuggestionsFeedback::DmScope::Yes.new(params: dm_params).call
  end

  context 'when context switch happens from channel to DM' do
    it 'posts helpful feedback to channel and updates feedback button with helpful message in DM' do
      allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(double('FreshconnectProxy', status: 200, body: {}))
      expect(ServiceBot::Actions::SlackHooks).to receive(:new).with(payload: expected_update_payload).and_return(double('SlackHooks', call: 'success'))
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: expected_feedback_payload).and_return(double('PostMessage', call: 'success'))
      ServiceBot::ExperienceHandler::Slack::SolutionSuggestionsFeedback::DmScope::Yes.new(params: context_switch_params).call
    end
  end

  context 'when thumbs up feedback is given' do
    it 'posts to channel and updates feedback button with helpful message in DM' do
      allow(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).to receive(:new).and_return(double(call: true))
      allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(double('FreshconnectProxy', status: 200, body: {}))
      expect(ServiceBot::Actions::SlackHooks).to receive(:new).with(payload: expected_update_payload).and_return(double('SlackHooks', call: 'success'))
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: expected_feedback_payload).and_return(double('PostMessage', call: 'success'))
      ServiceBot::ExperienceHandler::Slack::SolutionSuggestionsFeedback::DmScope::Yes.new(params: context_switch_params({ext_channel_id: "1233"})).call
      expect(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).to have_received(:new).with(params: {slack_channel_id:"1233", parent_thread_id: "1629101973.002100", workspace_id: "T029NCQJDAA"}, emoji_name: 'thumbsup')
    end
  end

  context ' when user is language is other than english' do
    it 'sets user locale' do
      new_user = add_new_user(@account, { language: 'de' })
      new_user.make_current
      ServiceBot::ExperienceHandler::Slack::SolutionSuggestionsFeedback::DmScope::Yes.new(params: dm_params).call
      expect(I18n.locale).to eq(:de)
      new_user.destroy
    end
  end

  def stub_agent_deployed_on_slack(deployed:)
    allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(deployed)
    allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
      .with(Account.current.id, 'SLACK')
      .and_return(deployed)
  end

  context 'when agent is deployed on Slack at account level' do
    before { @agent.make_current }

    it 'deletes feedback buttons via SlackHooks and skips thanks update and PostMessage while still adding emoji in DM' do
      stub_agent_deployed_on_slack(deployed: true)
      emoji = instance_double(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper, call: true)
      allow(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).to receive(:new).and_return(emoji)
      allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(double('FreshconnectProxy', status: 200, body: {}))
      expect(ServiceBot::Actions::PostMessage).not_to receive(:new)
      expect(ServiceBot::Actions::SlackHooks).to receive(:new).with(payload: expected_delete_payload).and_return(double('SlackHooks', call: 'success'))
      described_class.new(params: dm_params).call
      expect(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).to have_received(:new).with(params: dm_params, emoji_name: 'thumbsup')
    end
  end
end
