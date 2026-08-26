# frozen_string_literal: true

require 'spec_helper'

RSpec.describe IntegrationServices::Services::SlackService do
  include Ticket::TicketsTestHelper
  include WorkspaceHelper

  setup :activate_authlogic

  let(:slack_app) {}
  let(:meta_data) { { user_agent: 'RSpec' } }
  let(:token) { 'valid-token' }
  let(:user_id) { 'U12345678' }
  let(:channel_id) { 'C12345678' }
  let(:body_hash) { { channel: channel_id, text: 'Hello from RSpec!' } }

  before do
    @account.reload
    log_in(@agent)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(true)
    slack_app = FactoryBot.build(
      :installed_application,
      application_id: Integrations::Application.find_by(name: 'slack').id,
      account_id: @account.id,
      configs: { inputs: slack_config_params(true) }
    )
    slack_app.save
    @workspace = create_workspaces({state: Workspace::WORKSPACE_STATE[:active], primary: false})
    custom_status = @account.ticket_statuses.first
    @ticket = create_ticket({workspace_id: @workspace.display_id, requester_id: @agent.id, display_id: 'sm_ticket',
                             status: custom_status, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]}, nil)
    @payload = {
      act_hash: { user_slack_token: 'token', user_id: @agent.id, user_name: @agent.name,
                  push_to: 'dm_agent' }, act_on_object: create_ticket
    }
    @service = described_class.new(slack_app, @payload, meta_data)
    @payload[:act_on_object].responder = @agent
    @payload[:act_on_object].save!
    @user_credentials = FactoryBot.build(:integration_user_credential,
                                          account_id: @account.id,
                                          user_id: @agent.id,
                                          installed_application_id: slack_app.id,
                                          auth_info: { username: 'vasanth+01@freshdesks.com', password: 'passwrod',
                                                       'oauth_token' => 'token'},
                                          remote_user_id: 'U12345')
    @user_credentials.save!

    allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
    allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
    allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache?).and_return(Account.current.priority_matrix_values_from_cache)
    allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(false)
    allow_any_instance_of(Helpdesk::Ticket).to receive(:conditions_priority_matrix).and_return(false)
  end

  describe '.title' do
    it 'returns the correct title' do
      expect(described_class.title).to eq 'Slack_V2'
    end
  end

  describe '.slack_usage_events' do
    it 'returns the correct slack usage events' do
      expect(described_class.slack_usage_events).to eq %i[push_to_slack slash_command]
    end
  end

  describe '#receive_channels' do
    it 'returns a list of channels' do
      allow(@service).to receive_message_chain(:channel_resource,
                                               :list).and_return([{ name: 'channel_name', id: channel_id }])
      response = @service.receive_channels
      expect(response[:error]).to be false
      expect(response[:channels][:private]).not_to be_empty
      expect(response[:channels][:public]).not_to be_empty
    end

    it 'throws error' do
      allow(@service).to receive_message_chain(:channel_resource, :list).and_raise(StandardError, 'Channel Error')
      response = @service.receive_channels
      expect(response[:error]).to be true
    end
  end

  describe '#receive_history' do
    it 'returns the history of a conversation' do
      allow(@service).to receive_message_chain(:im_resource, :history).and_return([{ text: 'Message history' }])
      response = @service.receive_history(token)
      expect(response[:error]).to be false
      expect(response[:history]).not_to be_empty
    end

    it 'throws error for history' do
      allow(@service).to receive_message_chain(:im_resource, :history).and_raise(StandardError)
      response = @service.receive_history(token)
      expect(response[:error]).to be true
    end
  end

  describe '#receive_open' do
    it 'returns the opened channel' do
      allow(@service).to receive_message_chain(:im_resource, :open).and_return(channel_id)
      response = @service.receive_open(user_id)
      expect(response[:error]).to be false
      expect(response[:open]).to eq(channel_id)
    end

    it 'throws error' do
      allow(@service).to receive_message_chain(:im_resource, :open).and_raise(StandardError)
      response = @service.receive_open(user_id)
      expect(response[:error]).to be true
    end
  end

  describe '#receive_test' do
    it 'returns authentication test result' do
      allow(@service).to receive_message_chain(:auth_resource, :test).and_return({ ok: true })
      response = @service.receive_test(token)
      expect(response[:error]).to be false
      expect(response[:test][:ok]).to be true
    end

    it 'throws error' do
      allow(@service).to receive_message_chain(:auth_resource, :test).and_raise(StandardError)
      response = @service.receive_test(token)
      expect(response[:error]).to be true
    end
  end

  describe '#receive_users_list' do
    it 'returns a list of users' do
      allow(@service).to receive_message_chain(:user_resource,
                                               :list).and_return([{ id: user_id, name: 'username',
                                                                    profile: { email: 'user@example.com' } }])
      response = @service.receive_users_list
      expect(response[:error]).to be false
      expect(response[:users_list]).not_to be_empty
    end

    it 'throws error' do
      allow(@service).to receive_message_chain(:user_resource, :list).and_raise(StandardError)
      response = @service.receive_users_list
      expect(response[:error]).to be true
    end
  end

  describe '#receive_post_message' do
    it 'posts a message to a channel' do
      allow(@service).to receive_message_chain(:chat_resource, :post_message).and_return({ ok: true })
      response = @service.receive_post_message(body_hash)
      expect(response[:error]).to be false
      expect(response[:post_notice][:ok]).to be true
    end

    it 'throws error' do
      allow(@service).to receive_message_chain(:chat_resource, :post_message).and_raise(StandardError)
      response = @service.receive_post_message(body_hash)
      expect(response[:error]).to be true
    end
  end

  describe '#receive_auth_info' do
    it 'returns the authentication information' do
      allow(@service).to receive_message_chain(:auth_resource, :test).and_return({ ok: true })
      response = @service.receive_auth_info
      expect(response[:error]).to be false
      expect(response[:auth_info][:ok]).to be true
    end

    it 'throws error' do
      allow(@service).to receive_message_chain(:auth_resource, :test).and_raise(StandardError)
      response = @service.receive_auth_info
      expect(response[:error]).to be true
    end
  end

  describe '#receive_team_info' do
    it 'returns the team information' do
      allow(@service).to receive_message_chain(:team_resource, :info).and_return({ team: 'team_info' })
      response = @service.receive_team_info
      expect(response[:error]).to be false
      expect(response[:team_info][:team]).to eq('team_info')
    end

    it 'throws error' do
      allow(@service).to receive_message_chain(:team_resource, :info).and_raise(StandardError)
      response = @service.receive_team_info
      expect(response[:error]).to be true
    end
  end

  describe '#receive_user_info' do
    it 'returns the user information' do
      allow(@service).to receive_message_chain(:user_resource, :info).and_return({ user: 'user_info' })
      response = @service.receive_user_info(user_id)
      expect(response[:error]).to be false
      expect(response[:user_info][:user]).to eq('user_info')
    end

    it 'throws error' do
      allow(@service).to receive_message_chain(:user_resource, :info).and_raise(StandardError)
      response = @service.receive_user_info(user_id)
      expect(response[:error]).to be true
    end
  end

  describe '#get_user_details' do
    it 'returns the user details by email' do
      email = @agent.email
      allow(@service).to receive_message_chain(:user_resource, :user_by_email).and_return({ id: user_id })
      response = @service.get_user_details(email)
      expect(response[:error]).to be false
      expect(response[:user][:id]).to eq(user_id)
    end

    it 'throws error' do
      email = 'user@example.com'
      allow(@service).to receive_message_chain(:user_resource, :user_by_email).and_raise(StandardError)
      response = @service.get_user_details(email)
      expect(response[:error]).to be true
    end
  end

  describe '#receive_push_to_slack' do
    context 'when push_to is dm_agent' do
      it 'sends a direct message to the agent' do
        allow(@service).to receive(:agent_slack_id).and_return('U12345')
        allow(@service).to receive(:receive_open).and_return(open: 'D12345')
        allow(@service).to receive(:receive_post_message).and_return({ ok: true })
        @service.receive_push_to_slack
        expect(@service).to have_received(:receive_post_message)
      end
    end

    context 'when push_to is dm_requester' do
      it 'sends a direct message to the requester' do
        @payload[:act_hash][:push_to] = 'dm_requester'
        allow(@service).to receive(:requester_slack_id).and_return('U12345')
        allow(@service).to receive(:receive_open).and_return(open: 'D12345')
        allow(@service).to receive(:receive_post_message).and_return({ ok: true })
        @service.receive_push_to_slack
        expect(@service).to have_received(:receive_post_message)
      end
    end

    context 'when push_to is a channel' do
      it 'posts a message to the specified channel' do
        # {}stub_request(any, "https://slack.com/api/chat.postMessage").to_return({status: 200, body: ""})
        @payload[:act_hash][:push_to] = 'C12345'
        response = @service.receive_push_to_slack
        expect(response[:error]).to be(true)
      end
    end
  end

  describe '#receive_slash_command' do
    before do
      allow_any_instance_of(IntegrationServices::Services::Slack::UserResource).to receive(:info)
        .and_return({ 'profile' => { 'email' => 'sample@freshservice.com' }, 'name' => 'Requester Name' })
    end

    it 'creates a ticket if user and requester are present' do
      allow(@service).to receive(:slack_user_id).and_return('U12345')
      allow(@service).to receive(:receive_im_user).and_return({ dm_user: 'U67890' })
      allow(@service).to receive(:create_fd_user).and_return(double('Requester'))
      allow(@service).to receive(:create_ticket).and_return(true)
      @service.receive_slash_command
      expect(@service).to have_received(:create_ticket)
    end

    it 'returns nil when dm_user has error' do
      allow(@service).to receive(:slack_user_id).and_return('U12345')
      allow(@service).to receive(:receive_im_user).and_return({error: 'error'})
      allow(@service).to receive(:create_fd_user).and_return(double('Requester'))
      allow(@service).to receive(:create_ticket).and_return(true)
      result = @service.receive_slash_command
      expect(result).to be(nil)
    end

    it 'creates fd user for requestorr' do
      allow_any_instance_of(IntegrationServices::Services::Slack::ChatResource).to receive(:post_message).and_return(true)
      allow_any_instance_of(IntegrationServices::Services::Slack::Processor::TicketProcessor)
        .to receive(:create_ticket).and_return('ticket_url')
      allow_any_instance_of(IntegrationServices::Services::Slack::UserResource).to receive(:info)
        .and_return({ 'profile' => { 'email' => 'sample@bla.com' }, 'name' => 'Requester Name' })
      allow_any_instance_of(IntegrationServices::Services::Slack::UserResource).to receive(:list)
        .and_return({'members' => [{'profile' => {'email' => 'sample@bla.com'}, 'name' => 'Requester Name'}]})
      allow_any_instance_of(IntegrationServices::Services::Slack::ImResource).to receive(:history)
        .and_return({ error: '', history: {conversation: 'conversation'} })
      allow(@service).to receive(:slack_user_id).and_return('U12345')
      allow(@service).to receive(:receive_im_user).and_return({ dm_user: 'U67890' })
      result = @service.receive_slash_command
      expect(result[:post_notice]).to be(true)
    end
  end

  describe '#receive_im_user' do
    it 'returns the direct message user ID' do
      allow(@service).to receive_message_chain(:channel_resource,
                                               :list).and_return([{ 'id' => channel_id, 'user' => user_id }])
      response = @service.receive_im_user(token, channel_id)
      expect(response[:error]).to be false
      expect(response[:dm_user]).to eq(user_id)
    end
  end

  describe '#get_user_info' do
    it 'returns the user information if present' do
      allow(@service).to receive(:receive_user_info).and_return({ user_info: { name: 'User' } })
      response = @service.send(:get_user_info, user_id)
      expect(response).to eq(name: 'User')
    end
  end

  describe '#notify_slash_command_user' do
    before do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
      allow_any_instance_of(IntegrationServices::Services::Slack::ChatResource).to receive(:post_message).and_return(true)
      allow_any_instance_of(IntegrationServices::Services::Slack::Processor::TicketProcessor)
        .to receive(:create_ticket).and_return('ticket_url')
      allow_any_instance_of(IntegrationServices::Services::Slack::UserResource).to receive(:info)
        .and_return({ 'profile' => { 'email' => 'sample@bla.com' }, 'name' => 'Requester Name' })
      allow_any_instance_of(IntegrationServices::Services::Slack::UserResource).to receive(:list)
        .and_return({'members' => [{'profile' => {'email' => 'sample@bla.com'}, 'name' => 'Requester Name'}]})
      allow_any_instance_of(IntegrationServices::Services::Slack::ImResource).to receive(:history)
        .and_return({ error: '', history: {conversation: 'conversation'} })
    end

    it 'case 1 when ticket_url is present' do
      result = @service.send(:notify_slash_command_user, double('auth_info' => {'oauth_token' => 'token'}),
                             'ticket_url')
      expect(result).to eq({error: false, post_notice: true})
    end

    it 'case 2 when no ticket_url' do
      result = @service.send(:notify_slash_command_user, double('auth_info' => {'oauth_token' => 'token'}), '')
      expect(result).to eq({error: false, post_notice: true})
    end
  end

  describe '#create_or_update_user_cred' do
    it '#create_or_update_user_cred' do
      result = @service.send(:create_or_update_user_cred, @agent, 'remote_user_id', {})
      expect(result[:installed_application_id]).to be(@service.installed_app.id)
    end

    it '#get_user' do
      result = @service.send(:get_user)
      expect(result[:user]).to be(nil)
      expect(result[:user_cred]).to be(nil)
    end
  end

  def slack_config_params(allow_slash_command, action = false)
    allow_dm = action ? '1' : true
    params = {
      'public_channels' => ['C2A105MPA'],
      'public_labels' => '#general',
      'private_channels' => %w[G9L2GGLQ5 C12345],
      'private_labels' => '#p1',
      'allow_dm' => allow_dm,
      'allow_slash_command' => allow_slash_command,
      'team_id' => 'T2A0X8M4L'
    }
    unless action
      params['oauth_token'] = 'xoxp-sampletoken'
      params['bot_token'] = 'xoxb-bottoken'
    end
    params
  end
end
