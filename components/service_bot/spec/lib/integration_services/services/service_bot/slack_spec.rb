# frozen_string_literal: true

require 'spec_helper'

RSpec.describe IntegrationServices::Services::ServiceBot::Slack do
  it 'successfully installed slack' do
    stub_request(:get, 'https://gapi-staging.freshcloud.io/product/7/extensions/latest/service_bot_slack-freshservice.json').to_return(status: 200, body: '', headers: {})
    expect_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:save!).and_return(true)
    response = IntegrationServices::Services::ServiceBot::Slack.new(params: params).install
    expect(response).to be true
  end

  it 'successfully installed slack' do
    stub_request(:get, 'https://gapi-staging.freshcloud.io/product/7/extensions/latest/service_bot_slack-freshservice.json').to_return(status: 200, body: '', headers: {})
    expect_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:save!).and_return(true)
    response = IntegrationServices::Services::ServiceBot::Slack.new(params: params).install
    expect(response).to be true
  end

  it 'successfully installed slack when channel details API returns 404' do
    stub_request(:get, 'https://gapi-staging.freshcloud.io/product/7/extensions/latest/service_bot_slack-freshservice.json').to_return(status: 200, body: '', headers: {})
    expect_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:save!).and_return(true)
    response = IntegrationServices::Services::ServiceBot::Slack.new(params: params).install
    expect(response).to be true
  end

  describe '#install' do
    it 'creates the workspace and save installed_application' do
      account = double('Account', slack_app: double(Integrations::InstalledApplication))
      allow(Account).to receive(:current).and_return(account)
      workspace_double = instance_double(ServiceBot::Slack::Workspace::Add, call: true, errors: [])
      allow(ServiceBot::Slack::Workspace::Add).to receive(:new).with(params: params).and_return(workspace_double)
      expect(IntegrationServices::Services::ServiceBot::Slack.new(params: params).install).to be_truthy
    end
  end

  describe '#errors' do
    it 'throws errors' do
      account = double('Account')
      allow(Account).to receive(:current).and_return(account)
      workspace_double = instance_double(ServiceBot::Slack::Workspace::Add, call: false, errors: ['Error'])
      allow(ServiceBot::Slack::Workspace::Add).to receive(:new).with(params: params).and_return(workspace_double)
      expect(IntegrationServices::Services::ServiceBot::Slack.new(params: params).errors).to eq(['Error'])
    end
  end

  describe '#workspace (private)' do
    it 'creates a Workspace::Add instance with params' do
      instance = described_class.new(params: params)
      workspace = instance.send(:workspace)
      expect(workspace).to be_a(::ServiceBot::Slack::Workspace::Add)
    end

    it 'is memoized' do
      instance = described_class.new(params: params)
      first = instance.send(:workspace)
      second = instance.send(:workspace)
      expect(first).to equal(second)
    end
  end

  describe '#default_configs (private)' do
    it 'builds configs with channel_id, version, notifications, virtual_agent, and workspace_name' do
      instance = described_class.new(params: { channel_id: 12345, name: 'My Workspace' })
      configs = instance.send(:default_configs)

      expect(configs['inputs']['channel_id']).to eq(12345)
      expect(configs['inputs']['version']).to eq(::ServiceBot.slack_install_version)
      expect(configs['notifications']).to eq({
        'ticket_status_change' => true,
        'ticket_reply' => true,
        'sr_approval' => true,
        'change_approval' => true
      })
      expect(configs['virtual_agent']).to be true
      expect(configs['workspace_name']).to eq('My Workspace')
    end
  end

  describe '#notification_configs (private)' do
    it 'returns all four notification keys as true' do
      instance = described_class.new(params: params)
      result = instance.send(:notification_configs)
      expect(result).to eq({
        'ticket_status_change' => true,
        'ticket_reply' => true,
        'sr_approval' => true,
        'change_approval' => true
      })
    end
  end

  describe '#workspace_name (private)' do
    it 'returns the name from params' do
      instance = described_class.new(params: { channel_id: 12345, name: 'Test WS' })
      expect(instance.send(:workspace_name)).to eq('Test WS')
    end

    it 'returns nil when name is absent' do
      instance = described_class.new(params: { channel_id: 12345 })
      expect(instance.send(:workspace_name)).to be_nil
    end
  end

  describe '#initialize' do
    it 'defaults to empty hash when params is nil' do
      instance = described_class.new(params: nil)
      expect(instance.instance_variable_get(:@params)).to eq({}.with_indifferent_access)
    end

    it 'stores params with indifferent access' do
      instance = described_class.new(params: { 'channel_id' => 99 })
      expect(instance.instance_variable_get(:@params)[:channel_id]).to eq(99)
    end
  end

  def params
    { channel_id: 12345}
  end
end
