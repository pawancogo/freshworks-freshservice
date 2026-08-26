# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::Slack::SaveConfigs do

  let(:account) { instance_double(Account, id: 1, instance_management_enabled?: false) }
  let(:params) { { 'channel_unique_id' => 'ABCD1234' } }
  let(:installed_application) { instance_double(Integrations::InstalledApplication, configs: {}, save!: true, save: true) }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:installed_app_data).with(:service_bot_slack).and_return(nil)
    allow(ServiceBot::Slack::InstallationConfigs).to receive(:states).and_return({ upgrade_available: false, virtual_agent: false, collaborate: false })
  end

  describe '#set_configs' do
    context 'with multi slack workspace' do
      it 'merges configuration in integrated_resources' do
        allow(account).to receive(:slack_app).and_return(installed_application)
        workspace_resource = double(
          Integrations::IntegratedResource,
          remote_integratable_id: 'ABCD1234',
          configs: {
            workspace_name: 'TestWorkspace',
            channel_id: 12345,
            notifications: {
              ticket_status_change: true,
              ticket_reply: true,
              sr_approval: true,
              change_approval: true
            },
            virtual_agent: true
          }
        )
        allow(installed_application).to receive(:integrated_resources).and_return([workspace_resource])
        allow(workspace_resource).to receive(:save!).and_return(true)
        allow(workspace_resource).to receive(:configs=)
        allow_any_instance_of(ServiceBot::Slack::SaveConfigs).to receive(:integrated_resource).and_return(workspace_resource)
        expect { ServiceBot::Slack::SaveConfigs.new(params: params).send(:set_configs) }.not_to raise_error
      end
    end
  end

  describe '#save_collaborate_config' do
    context 'with multi slack workspace' do
      it 'saves collaborate_slack_config' do
        allow(ServiceBot::Slack::InstallationConfigs).to receive(:states).and_return({ collaborate: true })
        collaboration  = double("Config", config: { slack: { enabled: true, workspace_id: 'ABCD1234' } }, save!: true)
        allow(Config).to receive(:collaboration).and_return(collaboration)
        allow(collaboration).to receive(:config=)
        expect { ServiceBot::Slack::SaveConfigs.new(params: params).send(:save_collaborate_config) }.not_to raise_error
      end
    end
  end

  describe '#single_workspace?' do
    context 'with multi slack workspace' do
      it 'return false for second workspace update' do
        allow(account).to receive(:slack_app).and_return(installed_application)
        allow(account).to receive(:installed_app_data).with(:service_bot_slack).and_return(installed_application)
        workspace_resource = double(
          Integrations::IntegratedResource,
          remote_integratable_id: 'ABCD1234',
          configs: {
            workspace_name: 'TestWorkspace',
            channel_id: 12345,
            notifications: {
              ticket_status_change: true,
              ticket_reply: true,
              sr_approval: true,
              change_approval: true
            },
            virtual_agent: true
          }
        )
        allow(installed_application).to receive(:integrated_resources).and_return([workspace_resource, workspace_resource])
        allow(ServiceBot::Slack::InstallationConfigs).to receive(:states).and_return({ collaborate: true })
        save_configs = ServiceBot::Slack::SaveConfigs.new(params: params)
        @agent.make_current
        allow(save_configs).to receive(:set_configs).and_return(true)
        expect { save_configs.call }.not_to raise_error
        expect { save_configs.send(:single_workspace?) }.not_to raise_error
      end
    end
  end

  describe '#set_va_testing_config' do
    let(:testing_config_service) { instance_double(ServiceBot::Services::TestingConfigService) }

    context 'with multi slack workspace' do
      it 'should save configs in integrated_resource' do
        workspace_resource = double(
          Integrations::IntegratedResource,
          remote_integratable_id: 'ABCD1234',
          config_data: {
            workspace_name: 'TestWorkspace',
            channel_id: 12345,
            notifications: {
              ticket_status_change: true,
              ticket_reply: true,
              sr_approval: true,
              change_approval: true
            },
            virtual_agent: true
          }
        )

        allow(account).to receive(:slack_app).and_return(installed_application)
        allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).with(workspace_id: 'ABCD1234').and_return(workspace_resource)
        allow(workspace_resource).to receive(:save!).and_return(true)
        allow(workspace_resource).to receive(:configs=)
        allow(workspace_resource).to receive(:configs).and_return(workspace_resource.config_data)
        allow(ServiceBot::Services::TestingConfigService).to receive(:new).with(params: {channel_type: 'slack', workspace_id: 'ABCD1234'}).and_return(testing_config_service)
        allow(testing_config_service).to receive(:set_activation_reminder)
        expect { ServiceBot::Slack::SaveConfigs.new(params: params).send(:set_va_testing_config) }.not_to raise_error
      end
    end

  end

  describe '#update_version' do
    let(:current_workspace) { instance_double('ServiceBot::Slack::CurrentWorkspace', configs: {}) }
    let(:workspace_id) { 'ABCD1234' }
    let(:version ) { '4' }
    it "should update version" do
      allow(ServiceBot).to receive(:slack_install_version).and_return(version)
      allow(ServiceBot::Slack::CurrentWorkspace).to receive(:new)
                                                      .with(workspace_id: workspace_id)
                                                      .and_return(current_workspace)
      allow(current_workspace).to receive(:configs=)
      allow(current_workspace).to receive(:save!)
      expect(current_workspace).to receive(:configs=).with({ version: version })
      expect(current_workspace).to receive(:save!)
      ServiceBot::Slack::SaveConfigs.new(params: params).send(:update_version)
    end
  end
end
