# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::ExperienceHandler::Slack::SolutionSuggestionsFeedback::DmScope::No do

  def params
    { 'app_users' => [ { 'role' => 2, 'user_id' => 107960, 'profile' => { 'is_oauth_done' => 0, 'bot' => false, 'profile_id' => 84206, 'name' => 'Gnanasuriyan Gnanaoli', 'is_bot' => false, 'profile_unique_id' => 'sample@freshservice.com', 'external_user_id' => 'U01H2FWMTK3' } } ], 'client' => { 'channel_unique_id' => 'T01E2HECPHA', 'account_id' => 1, 'account_domain' => 'suryabot-jun-3-prestaging.freshmrr.com', 'account_cname' => '', 'org_id' => 320442483083144950, 'name' => 'fs-bifrost-test', 'owner_application_id' => 3, 'channel_id' => 7839866231326566167, 'application_id' => 15 }, 'action_block' => { 'payload_type' => 'block_actions', 'payload' => { 'container' => { 'ephemeral' => false, 'attachmentId' => nil, 'text' => nil, 'type' => 'message', 'messageTs' => '1625582655.000800', 'app_unfurl' => false, 'channelId' => 'D024KKACFAL' }, 'apiAppId' => 'A0147QT6QJ0', 'enterprise' => nil, 'triggerId' => '2257831485713.1478592431588.3e8ee48f702454d36638f285228a1726', 'channel' => { 'name' => 'directmessage', 'id' => 'D024KKACFAL' }, 'team' => { 'domain' => 'fs-bifrost-test', 'id' => 'T01E2HECPHA', 'enterpriseId' => nil, 'enterpriseName' => nil }, 'type' => 'block_actions', 'message' => { 'itemType' => nil, 'attachments' => nil, 'unfurlLinks' => false, 'replyUsersCount' => nil, 'hidden' => false, 'upload' => false, 'purpose' => nil, 'channel' => nil, 'replyUsers' => nil, 'type' => 'message', 'displayAsBot' => false, 'lastRead' => nil, 'subscribed' => false, 'file' => nil, 'starred' => false, 'subtype' => nil, 'clientMsgId' => nil, 'threadBroadcast' => false, 'intro' => false, 'pinnedTo' => nil, 'root' => nil, 'latestReply' => nil, 'inviter' => nil, 'text' => "This content can't be displayed.", 'botId' => 'B024KKAC20Y', 'locked' => false, 'wibblr' => false, 'unfurlMedia' => false, 'item' => nil, 'edited' => nil, 'blocks' => [ { 'blockId' => 'wNxCc', 'text' => { 'text' => '*Was this helpful?*', 'type' => 'mrkdwn', 'verbatim' => false }, 'type' => 'section', 'fields' => nil, 'accessory' => nil }, { 'blockId' => '/8kA', 'elements' => [ { 'confirm' => nil, 'actionId' => 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO', 'style' => 'danger', 'text' => { 'emoji' => true, 'text' => ':thumbsdown: No', 'type' => 'plain_text' }, 'type' => 'button', 'value' => '{"action_id":"FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO","group_id":1416,"parent_thread_id":"1625582653.013400","channel_unique_id":null,"trace_id":"45d146c5-51a2-4948-b25b-6d8f2743f18f","conversation_id":"b075179c-c9cb-4e24-9c9a-3ef432279aa9","query_text":"<@U02420KALA0> private"}', 'url' => nil }, { 'confirm' => nil, 'actionId' => 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES', 'style' => 'primary', 'text' => { 'emoji' => true, 'text' => ':thumbsup: Yes', 'type' => 'plain_text' }, 'type' => 'button', 'value' => '{"group_id":1416,"parent_thread_id":"1625582653.013400","trace_id":"45d146c5-51a2-4948-b25b-6d8f2743f18f","conversation_id":"b075179c-c9cb-4e24-9c9a-3ef432279aa9","query_text":"<@U02420KALA0> private","channel_unique_id":null}', 'url' => nil } ], 'type' => 'actions' } ], 'parentUserId' => nil, 'team' => 'T01E2HECPHA', 'xfiles' => nil, 'icons' => nil, 'botLink' => nil, 'replyCount' => nil, 'replies' => nil, 'files' => nil, 'topic' => nil, 'reactions' => nil, 'botProfile' => nil, 'comment' => nil, 'threadTs' => nil, 'user' => 'U02420KALA0', 'username' => nil, 'ts' => '1625582655.000800' }, 'token' => 'dummy', 'responseUrl' => 'https://hooks.slack.com/actions/T01E2HECPHA/2230451222743/TSKGXXGywqfJBcoq8JAdQE0j', 'view' => nil, 'enterpriseInstall' => false, 'state' => { 'values' => {} }, 'user' => { 'teamId' => 'T01E2HECPHA', 'name' => 'gnanasuriyan.gnanaoli', 'id' => 'U01H2FWMTK3', 'username' => 'gnanasuriyan.gnanaoli' }, 'actions' => [ { 'initialOption' => nil, 'initialConversations' => nil, 'selectedChannel' => nil, 'type' => 'button', 'selectedDate' => nil, 'selectedConversations' => nil, 'initialChannel' => nil, 'selectedConversation' => nil, 'selectedOptions' => nil, 'text' => { 'emoji' => true, 'text' => ':thumbsdown: No', 'type' => 'plain_text' }, 'placeholder' => nil, 'value' => '{"action_id":"FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO","group_id":1416,"parent_thread_id":"1625582653.013400","trace_id":"45d146c5-51a2-4948-b25b-6d8f2743f18f","conversation_id":"b075179c-c9cb-4e24-9c9a-3ef432279aa9","query_text":"<@U02420KALA0> private"}', 'actionTs' => '1625582694.314587', 'selectedTime' => nil, 'minQueryLength' => nil, 'selectedUsers' => nil, 'initialConversation' => nil, 'selectedChannels' => nil, 'selectedUser' => nil, 'initialUser' => nil, 'selectedOption' => nil, 'url' => nil, 'initialDate' => nil, 'initialUsers' => nil, 'blockId' => '/8kA', 'confirm' => nil, 'initialTime' => nil, 'initialChannels' => nil, 'initialOptions' => nil, 'actionId' => 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO' } ], 'action_id' => 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO', 'scope' => 'DM' }, 'channel_type' => 'SLACK', 'request_id' => '7f91bdf8-40e2-4250-9caf-7c730ff853a8' } }
  end
  # rubocop:enable Style/StringLiterals, Layout/SpaceAroundOperators

  def expected_delete_payload
    { channel_id: 7839866231326566167, slack_response_url: 'https://hooks.slack.com/actions/T01E2HECPHA/2230451222743/TSKGXXGywqfJBcoq8JAdQE0j', is_markdown: false, body: { delete_original: true } }
  end

  def expected_payload
    { channel_id: 7839866231326566167, slack_response_url: 'https://hooks.slack.com/actions/T01E2HECPHA/2230451222743/TSKGXXGywqfJBcoq8JAdQE0j', is_markdown: false, body: { :replace_original => true, 'text' => I18n.t('answer_bot.templates.not_helpful_feedback'), 'blocks' => [{ 'type' => 'divider' }, { 'type' => 'section', 'text' => { 'type' => 'mrkdwn', 'text' => I18n.t('answer_bot.templates.not_helpful_feedback') } }, { 'type' => 'actions', 'elements' => [{ 'type' => 'button', 'text' => { 'type' => 'plain_text', 'text' => 'Raise a ticket', 'emoji' => true }, 'value' => '{"trace_id":"45d146c5-51a2-4948-b25b-6d8f2743f18f","conversation_id":"b075179c-c9cb-4e24-9c9a-3ef432279aa9","query_text":"<@U02420KALA0> private","group_id":1416,"parent_thread_id":"1625582653.013400","channel_unique_id":null}', 'action_id' => 'FS_SERVICE_BOT_RAISE_A_TICKET_IN_DM' }] }] } }
  end

  def stub_agent_deployed_on_slack(deployed:)
    allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(deployed)
    allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
      .with(Account.current.id, anything)
      .and_return(deployed)
  end

  before { @agent.make_current }
  it 'Calls hooks api with not helpful message and raise ticket button' do
    allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(double('FreshconnectProxy', status: 200, body: {}))
    expect(ServiceBot::Actions::SlackHooks).to receive(:new).with(payload: expected_payload).and_return(double('SlackHooks', call: 'success'))
    ServiceBot::ExperienceHandler::Slack::SolutionSuggestionsFeedback::DmScope::No.new(params: params).call
  end

  it 'calls hooks api with not helpful message and raise ticket button with conversation summary api call' do
    allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(instance_double(ServiceBot::Freddy::ConvSummary, call: true))
    allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(double('FreshconnectProxy', status: 200, body: {}))
    feedback_message = ServiceBot::ExperienceHandler::Slack::SolutionSuggestionsFeedback::DmScope::No.new(params: params)
    allow(feedback_message).to receive(:conv_summary_from_freddy).and_call_original
    expect(ServiceBot::Actions::SlackHooks).to receive(:new).with(payload: expected_payload).and_return(double('SlackHooks', call: 'success'))
    feedback_message.call
    expect(feedback_message).to have_received(:conv_summary_from_freddy).once
    expect(ServiceBot::Freddy::ConvSummary).to have_received(:new).with(params: hash_including('conversation_id')).once
  end

  context 'when agent is deployed on Slack at account level' do
    it 'deletes feedback buttons via SlackHooks but skips conv summary and raise-ticket update' do
      stub_agent_deployed_on_slack(deployed: true)
      allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(double('FreshconnectProxy', status: 200, body: {}))
      expect(ServiceBot::Freddy::ConvSummary).not_to receive(:new)
      expect(ServiceBot::Actions::SlackHooks).to receive(:new).with(payload: expected_delete_payload).and_return(double('SlackHooks', call: 'success'))
      described_class.new(params: params).call
    end
  end

  context 'when studio is enabled but agent is not deployed on Slack' do
    before do
      allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
        .with(Account.current.id, 'SLACK')
        .and_return(false)
    end

    it 'takes the legacy path: conv summary and raise-ticket button update' do
      allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(double('FreshconnectProxy', status: 200, body: {}))
      expect(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(instance_double(ServiceBot::Freddy::ConvSummary, call: true))
      expect(ServiceBot::Actions::SlackHooks).to receive(:new).with(payload: expected_payload).and_return(double('SlackHooks', call: 'success'))
      described_class.new(params: params).call
    end
  end
end
