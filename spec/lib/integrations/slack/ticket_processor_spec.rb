# frozen_string_literal: false

require 'spec_helper'

RSpec.describe IntegrationServices::Services::Slack::Processor::TicketProcessor do
  include Ticket::TicketsTestHelper
  include WorkspaceHelper
  include ClientHelper

  setup :activate_authlogic

  let(:meta_data) { { user_agent: 'RSpec' } }
  let(:token) { 'valid-token' }
  let(:channel_id) { 'C12345678' }
  let(:body_hash) { { channel: channel_id, text: 'Hello from RSpec!' } }

  before do
    log_in(@agent)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(true)
    @slack_app = FactoryBot.build(
      :installed_application,
      application_id: Integrations::Application.find_by(name: 'slack').id,
      account_id: @account.id,
      configs: { inputs: slack_config_params(true) }
    )
    @slack_app.save!
    @account.reload
    @workspace = create_workspaces({state: Workspace::WORKSPACE_STATE[:active], primary: false})
    @ticket = create_ticket({workspace_id: @workspace.display_id, requester_id: @agent.id, display_id: 'sm_ticket',
                             status: @account.ticket_statuses.first, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]}, nil)
    @payload = {
      act_hash: { user_slack_token: 'token', user_id: @agent.id, user_name: @agent.name,
                  push_to: 'dm_agent' }, act_on_object: create_ticket
    }
    @payload[:act_on_object].responder = @agent
    @payload[:act_on_object].save!
    @user_credentials = FactoryBot.build(:integration_user_credential,
                                          account_id: @account.id,
                                          user_id: @agent.id,
                                          installed_application_id: @slack_app.id,
                                          auth_info: { username: 'vasanth+01@freshdesk.com',
                                                       password: 'VGVzdGluZ0AxMjM='},
                                          remote_user_id: 'U12345')
    @user_credentials.save!

    allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
    allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
    allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
  end

  describe '#create_ticket' do
    it 'creates a ticket and returns its URL conversation having text' do
      conversation = [{'user' => @agent.id, 'text' => 'message text'}]
      processor = described_class.new(@payload, @slack_app, conversation, [@agent], @agent, @agent)
      result = processor.create_ticket
      expect(result).to include("#{@account.url_protocol}://#{@account.host}/helpdesk/tickets")
    end

    it 'creates a ticket and returns its URL conversation having message text' do
      conversation = [{'user' => @agent.id, 'message' => {'text' => 'message text'}}]
      processor = described_class.new(@payload, @slack_app, conversation, [@agent], @agent, @agent)
      result = processor.create_ticket
      expect(result).to include("#{@account.url_protocol}://#{@account.host}/helpdesk/tickets")
    end

    context 'when account mode is MSP', account_mode: :msp do
      let(:conversation) { [{'user' => @agent.id, 'text' => 'message text'}] }
      before do
        Seeds::Account::Msp::HelpdeskTicketSources.new.seed
      end

      after do
        Helpdesk::TicketSource.where(account_id: @account.id).delete_all
        Seeds::Account::Msp::HelpdeskTicketSources.new.seed
      end

      context 'when user is an agent' do
        it 'creates ticket and returns URL using agent portal mapping' do
          processor = described_class.new(@payload, @slack_app, conversation, [@agent], @agent, @agent)
          result = processor.create_ticket
          expect(result).to include("#{@account.url_protocol}://#{Client.msp_client.portal.host}/helpdesk/tickets")
        end
      end

      context 'when user is a requester with client portal access' do
        let(:portal) { create_portal }
        let(:client) { create_client(@account, support_portal_id: portal.id) }
        let(:requester) { add_new_user(@account, workspace_id: client.display_id) }

        before do
          requester.make_current
        end

        it 'creates ticket and returns URL using requester client portal mapping' do
          processor = described_class.new(@payload, @slack_app, conversation, [@agent], @agent, requester)
          result = processor.create_ticket
          expect(result).to include("#{@account.url_protocol}://#{client.portal.host}/helpdesk/tickets")
        end
      end

      context 'when no current user' do
        let(:portal) { create_portal }
        let!(:client) { create_client(@account, support_portal_id: portal.id) }

        before do
          allow(User).to receive(:current).and_return(nil)
        end

        it 'creates ticket and returns URL using account domain' do
          # Update payload to use client workspace
          payload_with_client = @payload.merge(act_on_object: create_ticket(workspace_id: client.display_id))
          processor = described_class.new(payload_with_client, @slack_app, conversation, [@agent], @agent, @agent)
          result = processor.create_ticket
          expect(result).to include("#{@account.url_protocol}://#{@account.host}/helpdesk/tickets")
        end
      end
    end
  end

  private

  def create_portal(portal_url = "#{Faker::Internet.domain_name}.com")
    allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
    allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
    portal = Portal.new({name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: portal_url})
    portal.save!
    portal.reload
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
      params['oauth_token'] = 'xoxp-oauth_token'
      params['bot_token'] = 'xoxb-bot_token'
    end
    params
  end
end
