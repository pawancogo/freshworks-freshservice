# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::ExperienceHandler::Slack::SolutionSuggestionsFeedback::GroupScope::Yes do

  def params
    { "app_users" => [{ "role" => 1, "user_id" => 7839866231326643084, "profile" => { "is_oauth_done" => 1, "timezone" => "Asia/Kolkata", "bot" => false, "profile_id" => 7839866231326643004, "name" => "gnanasuriyan.gnanaoli", "is_bot" => false, "profile_unique_id" => "sample@freshservice.com", "external_user_id" => "U029VB1PUSF" } }], "client" => { "channel_unique_id" => "T029NCQJDAA", "account_id" => 1, "account_domain" => "surya-servicebot-staging-aug-2.freshmrr.com", "account_cname" => "", "org_id" => 342181577263614195, "name" => "surya-freshmrr-service-bot-staging", "owner_application_id" => 3, "channel_id" => 7839866231326566167, "application_id" => 15 }, "action_block" => { "payload_type" => "block_actions", "payload" => { "container" => { "ephemeral" => true, "attachmentId" => nil, "text" => nil, "type" => "message", "messageTs" => "1629103850.003400", "app_unfurl" => false, "channelId" => "C029S4GA5M3" }, "apiAppId" => "A01JPL1QGSK", "enterprise" => nil, "triggerId" => "2383960012131.2328432625350.5dc9e59dc33bac1c91ef5665f9184bfb", "channel" => { "name" => "va-for-slack-channels", "id" => "C029S4GA5M3" }, "team" => { "domain" => "suryafreshmrr-gvh1315", "id" => "T029NCQJDAA", "enterpriseId" => nil, "enterpriseName" => nil }, "type" => "block_actions", "message" => nil, "token" => "dummy", "responseUrl" => "https://hooks.slack.com/actions/T029NCQJDAA/2380736873861/pMdGXSLoROBkv01s4EowExCI", "view" => nil, "enterpriseInstall" => false, "state" => { "values" => {} }, "user" => { "teamId" => "T029NCQJDAA", "name" => "gnanasuriyan.gnanaoli", "id" => "U029VB1PUSF", "username" => "gnanasuriyan.gnanaoli" }, "actions" => [{ "initialOption" => nil, "initialConversations" => nil, "selectedChannel" => nil, "type" => "button", "selectedDate" => nil, "selectedConversations" => nil, "initialChannel" => nil, "selectedConversation" => nil, "selectedOptions" => nil, "text" => { "emoji" => true, "text" => ":thumbsup: Yes", "type" => "plain_text" }, "placeholder" => nil, "value" => "{\"group_id\":7839866231326582371,\"parent_thread_id\":\"1629103847.003100\",\"trace_id\":\"282b2a8a-1134-4b35-ac7f-d36c23337de7\",\"query_text\":\" printer issues\"}", "actionTs" => "1629103871.673450", "selectedTime" => nil, "minQueryLength" => nil, "selectedUsers" => nil, "initialConversation" => nil, "selectedChannels" => nil, "selectedUser" => nil, "initialUser" => nil, "selectedOption" => nil, "url" => nil, "initialDate" => nil, "initialUsers" => nil, "blockId" => "lEyKE", "confirm" => nil, "initialTime" => nil, "initialChannels" => nil, "initialOptions" => nil, "actionId" => "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES" }] }, "action_id" => "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES", "scope" => "GROUP" }, "channel_type" => "SLACK", "request_id" => "e19157d2-5ff3-4179-aa95-86c55d226196" }
  end
  # rubocop:enable Style/StringLiterals, Layout/SpaceAroundOperators

  def expected_delete_payload
    { channel_id: 7839866231326566167, slack_response_url: "https://hooks.slack.com/actions/T029NCQJDAA/2380736873861/pMdGXSLoROBkv01s4EowExCI", is_markdown: false, body: { delete_original: true } }
  end

  def expected_feedback_payload
    { is_markdown: false, body: { 'SLACK' => { 'text' => 'Thanks for your feedback', 'blocks' => [{ 'type' => 'section', 'text' => { 'type' => 'mrkdwn', 'text' => 'Thanks for your feedback' } }] } }, realm: 'slack', realm_thread_id: '1629103847.003100', realm_workspace_id: 'T029NCQJDAA', group_id: 7839866231326582371 }
  end

  def stub_agent_deployed_on_slack(deployed:)
    allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(deployed)
    allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
      .with(Account.current.id, 'SLACK')
      .and_return(deployed)
  end

  before { @agent.make_current }

  it 'Calls hooks api to delete feedback button and post was helpful message' do
    allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(double('FreshconnectProxy', status: 200, body: {}))
    expect(ServiceBot::Actions::SlackHooks).to receive(:new).with(payload: anything).and_return(double('SlackHooks', call: 'success'))
    expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('PostMessage', call: 'success'))
    described_class.new(params: params).call
  end

  context 'when agent is deployed on Slack at account level' do
    it 'deletes feedback buttons but skips posting helpful channel message' do
      stub_agent_deployed_on_slack(deployed: true)
      allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(double('FreshconnectProxy', status: 200, body: {}))
      expect(ServiceBot::Actions::PostMessage).not_to receive(:new)
      expect(ServiceBot::Actions::SlackHooks).to receive(:new).with(payload: anything).and_return(double('SlackHooks', call: 'success'))
      described_class.new(params: params).call
    end
  end
end
