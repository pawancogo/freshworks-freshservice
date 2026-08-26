# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::ExperienceHandler::Slack::SolutionSuggestionsFeedback::GroupScope::No do

  def params
    { 'app_users' => [{ 'role' => 1, 'user_id' => 7839866231326643084, 'profile' => { 'is_oauth_done' => 1, 'timezone' => 'Asia/Kolkata', 'bot' => false, 'profile_id' => 7839866231326643004, 'name' => 'gnanasuriyan.gnanaoli', 'is_bot' => false, 'profile_unique_id' => 'sample@freshservice.com', 'external_user_id' => 'U029VB1PUSF' } }], 'client' => { 'channel_unique_id' => 'T029NCQJDAA', 'account_id' => 1, 'account_domain' => 'surya-servicebot-staging-aug-2.freshmrr.com', 'account_cname' => '', 'org_id' => 342181577263614195, 'name' => 'surya-freshmrr-service-bot-staging', 'owner_application_id' => 3, 'channel_id' => 7839866231326566167, 'application_id' => 15 }, 'action_block' => { 'payload_type' => 'block_actions', 'payload' => { 'container' => { 'ephemeral' => true, 'attachmentId' => nil, 'text' => nil, 'type' => 'message', 'messageTs' => '1629105553.005400', 'app_unfurl' => false, 'channelId' => 'C029S4GA5M3' }, 'apiAppId' => 'A01JPL1QGSK', 'enterprise' => nil, 'triggerId' => '2384063331539.2328432625350.582e28c6c7adf7b208ebf3beeb99b773', 'channel' => { 'name' => 'va-for-slack-channels', 'id' => 'C029S4GA5M3' }, 'team' => { 'domain' => 'suryafreshmrr-gvh1315', 'id' => 'T029NCQJDAA', 'enterpriseId' => nil, 'enterpriseName' => nil }, 'type' => 'block_actions', 'message' => nil, 'token' => 'dummy', 'responseUrl' => 'https://hooks.slack.com/actions/T029NCQJDAA/2390064193140/iSuwc0o4ex2s0APavPZ7FUmm', 'view' => nil, 'enterpriseInstall' => false, 'state' => { 'values' => {} }, 'user' => { 'teamId' => 'T029NCQJDAA', 'name' => 'gnanasuriyan.gnanaoli', 'id' => 'U029VB1PUSF', 'username' => 'gnanasuriyan.gnanaoli' }, 'actions' => [{ 'initialOption' => nil, 'initialConversations' => nil, 'selectedChannel' => nil, 'type' => 'button', 'selectedDate' => nil, 'selectedConversations' => nil, 'initialChannel' => nil, 'selectedConversation' => nil, 'selectedOptions' => nil, 'text' => { 'emoji' => true, 'text' => ':thumbsdown: No', 'type' => 'plain_text' }, 'placeholder' => nil, 'value' => '{"action_id":"FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO","group_id":7839866231326582371,"parent_thread_id":"1629105551.005100","trace_id":"427765d0-8980-450b-8268-ee9c664135cf","conversation_id":"b075179c-c9cb-4e24-9c9a-3ef432279aa9","query_text":"printer issues"}', 'actionTs' => '1629105784.184828', 'selectedTime' => nil, 'minQueryLength' => nil, 'selectedUsers' => nil, 'initialConversation' => nil, 'selectedChannels' => nil, 'selectedUser' => nil, 'initialUser' => nil, 'selectedOption' => nil, 'url' => nil, 'initialDate' => nil, 'initialUsers' => nil, 'blockId' => 'tC5r', 'confirm' => nil, 'initialTime' => nil, 'initialChannels' => nil, 'initialOptions' => nil, 'actionId' => 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO' }] }, 'action_id' => 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO', 'scope' => 'GROUP' }, 'channel_type' => 'SLACK', 'request_id' => '7c8fb03e-2e99-46b2-a1ac-037a7650a18c' }
  end
  # rubocop:enable Style/StringLiterals, Layout/SpaceAroundOperators

  def expected_delete_payload
    { channel_id: 7839866231326566167, slack_response_url: 'https://hooks.slack.com/actions/T029NCQJDAA/2390064193140/iSuwc0o4ex2s0APavPZ7FUmm', is_markdown: false, body: { delete_original: true } }
  end

  def expected_raise_ticket_payload
    { is_markdown: false, visible_to: 'sample@freshservice.com', body: { 'SLACK' => { 'text' => I18n.t('answer_bot.templates.not_helpful_feedback'), 'blocks' => [{ 'type' => 'section', 'text' => { 'type' => 'mrkdwn', 'text' => I18n.t('answer_bot.templates.not_helpful_feedback')} }, { 'type' => 'actions', 'elements' => [{ 'type' => 'button', 'text' => { 'type' => 'plain_text', 'text' => 'Raise a ticket', 'emoji' => true }, 'value' => '{"trace_id":"427765d0-8980-450b-8268-ee9c664135cf","conversation_id":"b075179c-c9cb-4e24-9c9a-3ef432279aa9","query_text":"printer issues","group_id":7839866231326582371,"parent_thread_id":"1629105551.005100","channel_unique_id":null}', 'action_id' => 'FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP' }] }] } }, realm: 'slack', realm_thread_id: '1629105551.005100', realm_workspace_id: 'T029NCQJDAA', reference_id: nil, group_id: 7839866231326582371 }
  end

  def stub_agent_deployed_on_slack(deployed:)
    allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(deployed)
    allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
      .with(Account.current.id, 'SLACK')
      .and_return(deployed)
  end

  before { @agent.make_current }
  it 'Calls hooks api to delete the feedback button cards and post sorry not helpful message in group' do
    I18n.locale = 'en'
    allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(double('FreshconnectProxy', status: 200, body: {}))
    expect(ServiceBot::Actions::SlackHooks).to receive(:new).with(payload: expected_delete_payload).and_return(double('SlackHooks', call: 'success'))
    expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: expected_raise_ticket_payload).and_return(double('PostMessage', call: 'success'))
    ServiceBot::ExperienceHandler::Slack::SolutionSuggestionsFeedback::GroupScope::No.new(params: params).call
  end

  it 'calls hooks api with not helpful message and raise ticket button with conversation summary api call' do
    I18n.locale = 'en'
    allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(instance_double(ServiceBot::Freddy::ConvSummary, call: true))
    allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(double('FreshconnectProxy', status: 200, body: {}))
    feedback_message = ServiceBot::ExperienceHandler::Slack::SolutionSuggestionsFeedback::GroupScope::No.new(params: params)
    allow(feedback_message).to receive(:conv_summary_from_freddy).and_call_original
    expect(ServiceBot::Actions::SlackHooks).to receive(:new).with(payload: expected_delete_payload).and_return(double('SlackHooks', call: 'success'))
    expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: expected_raise_ticket_payload).and_return(double('PostMessage', call: 'success'))
    feedback_message.call
    expect(feedback_message).to have_received(:conv_summary_from_freddy).once
    expect(ServiceBot::Freddy::ConvSummary).to have_received(:new).with(params: hash_including('conversation_id')).once
  end

  context 'when agent is deployed on Slack at account level' do
    it 'still deletes feedback buttons but skips conv summary and ephemeral raise ticket' do
      I18n.locale = 'en'
      stub_agent_deployed_on_slack(deployed: true)
      allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(double('FreshconnectProxy', status: 200, body: {}))
      expect(ServiceBot::Freddy::ConvSummary).not_to receive(:new)
      expect(ServiceBot::Actions::PostMessage).not_to receive(:new)
      expect(ServiceBot::Actions::SlackHooks).to receive(:new).with(payload: expected_delete_payload).and_return(double('SlackHooks', call: 'success'))
      described_class.new(params: params).call
    end
  end
end
