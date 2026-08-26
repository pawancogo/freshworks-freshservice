# frozen_string_literal: true
require 'rails_helper'

RSpec.describe ServiceBot::Slack::WorkspaceResource, type: :model do
  let(:workspace) do
    instance_double(
      'Integrations::IntegratedResource',
      remote_integratable_id: 'ABCD1234',
      local_integratable_id: 1,
      local_integratable_type: 'SLACK',
      config_data: {
        workspace_name: 'test-workspace',
        channel_id: 12345,
        version: '3',
        notifications: {
          ticket_status_change: true,
          ticket_reply: true,
          sr_approval: false,
          change_approval: true
        },
        virtual_agent: true
      }
    )
  end
  let(:integrated_resources) { [workspace] }
  let(:slack_app) { double('Integrations::InstalledApplication', integrated_resources: integrated_resources) }
  let(:account) { double('Account', slack_app: slack_app) }

  before do
    allow(Account).to receive(:current).and_return(account)
  end

  describe '#all' do
    it 'returns an empty array if slack_app is nil' do
      allow(ServiceBot::Slack::WorkspaceResource).to receive(:slack_app).and_return(nil)
      expect(ServiceBot::Slack::WorkspaceResource.all).to eq([])
    end

    it 'returns resources mapped to WorkspaceResource instances' do
      expect(ServiceBot::Slack::WorkspaceResource.all.first).to be_a(ServiceBot::Slack::WorkspaceResource)
    end
  end

  describe '#where' do
    before do
      allow(account).to receive(:slack_app).and_return(slack_app)
      allow(slack_app).to receive(:integrated_resources).and_return(integrated_resources)
    end

    it 'returns an empty array if slack_app is nil' do
      allow(ServiceBot::Slack::WorkspaceResource).to receive(:slack_app).and_return(nil)
      expect(ServiceBot::Slack::WorkspaceResource.where(workspace_ids: ['ABCD1234'])).to eq([])
    end

    it 'returns filtered resources mapped to WorkspaceResource instances' do
      allow(ServiceBot::Slack::WorkspaceResource).to receive(:slack_app).and_return(slack_app)
      allow(integrated_resources).to receive(:where).and_return([workspace])
      expect(ServiceBot::Slack::WorkspaceResource.where(workspace_ids: ['ABCD1234']).first).to be_a(ServiceBot::Slack::WorkspaceResource)
    end
  end

  describe '#workspace_name' do
    it 'returns the workspace name from config data' do
      resource = ServiceBot::Slack::WorkspaceResource.new(workspace_id: 'ABCD1234', resource: workspace)
      expect(resource.workspace_name).to eq('test-workspace')
    end
  end

  describe '#configs' do
    it 'returns the stored config_data' do
      workspace_resource = ServiceBot::Slack::WorkspaceResource.new(resource: workspace)
      expect(workspace_resource.configs).to eq(workspace.config_data)
    end
  end

  describe '#notification_configs' do
    it 'returns the notifications from config data' do
      workspace_resource = ServiceBot::Slack::WorkspaceResource.new(resource: workspace)
      expect(workspace_resource.notification_configs).to eq(workspace.config_data[:notifications].with_indifferent_access)
    end
  end

  describe '#configs=' do
    it 'assigns config_data' do
      config_data = workspace.config_data
      allow(workspace).to receive(:config_data=)
      workspace_resource = ServiceBot::Slack::WorkspaceResource.new(resource: workspace)
      workspace_resource.configs = config_data
      expect(workspace_resource.configs).to eq(config_data)
    end
  end

  describe '#feature_configs' do
    it 'returns feature configurations for the workspace' do
      feature_configs = [{ name: 'virtual_agent', configs: workspace.config_data.deep_merge({virtual_agent: true, whitelisted_groups: [], legacy_va_customer: false, opt_for_advance_va: true})},
                        { name: 'collaborate', configs: { enabled: true , workspace_id: 'ABCD1234'} },
                        { name: 'oncall_scheduling', configs: nil }]
      allow(ServiceBot::Slack::FeatureConfigs).to receive(:new).with(params: { workspace_id: 'ABCD1234' }).and_return( double( call: feature_configs ))
      workspace_resource = ServiceBot::Slack::WorkspaceResource.new(resource: workspace)
      expect(workspace_resource.feature_configs).to eq(feature_configs)
    end
  end

  describe '#method_missing' do
    it 'delegates unknown methods to @resource if it responds to them' do
      workspace_resource = ServiceBot::Slack::WorkspaceResource.new(resource: workspace)
      allow(workspace).to receive(:local_integratable_type).and_return('slack')
      expect(workspace_resource.local_integratable_type).to eq('slack')
    end

    it 'raises NoMethodError if @resource does not respond to the method' do
      workspace_resource = ServiceBot::Slack::WorkspaceResource.new(resource: workspace)
      expect { workspace_resource.unknown_method }.to raise_error(NoMethodError)
    end
  end

  describe '#customize_url' do
    it 'returns a default Slack app URL' do
      resource = ServiceBot::Slack::WorkspaceResource.new(resource: workspace)
      expect(resource.customize_url).to eq("https://slack.com/apps/#{SERVICE_BOT_CONFIG[:slack][:app_id]}?tab=settings")
    end
  end

  describe '#notification_supported?' do
    context 'when ticket_status_change is true' do
      it 'returns true' do
        workspace_resource = ServiceBot::Slack::WorkspaceResource.new(resource: workspace)
        expect(workspace_resource.notification_supported?(options: {type: :requester_notification}, config_name: :ticket_status_change)).to eq(true)
      end
    end
    context 'when sr_approval is false' do
      it 'returns false' do
        workspace_resource = ServiceBot::Slack::WorkspaceResource.new(resource: workspace)
        expect(workspace_resource.notification_supported?(options: {type: :approval_notification}, config_name: :sr_approval)).to eq(false)
      end
    end
    context 'when ticket_status_change is true and group_notify is present' do
      it 'returns false' do
        workspace_resource = ServiceBot::Slack::WorkspaceResource.new(resource: workspace)
        expect(workspace_resource.notification_supported?(options: {type: :requester_notification, group_notify: true}, config_name: :ticket_status_change)).to eq(false)
      end
    end
  end
end
