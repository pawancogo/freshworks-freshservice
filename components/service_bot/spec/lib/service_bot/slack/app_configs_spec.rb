# frozen_string_literal: true
require 'rails_helper'

RSpec.describe ServiceBot::Slack::AppConfigs, type: :service do
  let(:slack_app_double) { instance_double('Integrations::InstalledApplication', configs: { 'workspace_name' => 'test_workspace' }) }
  FEATURE_CONFIGS = [{ name: 'virtual_agent', configs: { version: 3, workspace_name: 'workspace1', channel_id: 1234,
                                      notifications: {ticket_status_change: true, ticket_reply: true, sr_approval: true, change_approval: true},
                                      virtual_agent: true, whitelisted_groups: [], legacy_va_customer: false, opt_for_advance_va: true
                                    }
                      },
                      { name: 'collaborate', configs: { enabled: true , workspace_id: 'ABCD1234'} },
                      { name: 'oncall_scheduling', configs: nil }]

  describe '#call' do
    context 'when slack_app is not installed' do
      it 'returns installed as false' do
        @account.make_current
        app_configs = ServiceBot::Slack::AppConfigs.new.call
        expect(app_configs).to include(:uninstall_in_progress, :installed, :virtual_agent_with_esm, :ai_agent_deployed)
        expect(app_configs[:installed]).to eq(false)
        expect(app_configs[:ai_agent_deployed]).to eq(false)
      end
    end

    context 'when an ai agent is deployed on slack' do
      it 'returns ai_agent_deployed as true' do
        @account.make_current
        allow(Account.current).to receive(:chat_ai_agent_deployed_channels).and_return(
          slack: true,
          msteams: false,
          gchat: false,
          support_portal: false
        )

        app_configs = ServiceBot::Slack::AppConfigs.new.call

        expect(app_configs[:ai_agent_deployed]).to eq(true)
      end
    end

    context 'when slack_app is installed' do
      it 'returns workspaces array' do
        @account.make_current
        workspace_resource = double( Integrations::IntegratedResource,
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
        integrated_resources_double = instance_double( 'ActiveRecord::Relation', find_by: nil,
          where: [], to_a: [workspace_resource], map: [ServiceBot::Slack::WorkspaceResource.new(resource: workspace_resource)]
        )
        allow(workspace_resource).to receive(:configs).and_return(workspace_resource.config_data)
        slack_app = instance_double( Integrations::InstalledApplication, integrated_resources: integrated_resources_double )
        allow(Account.current).to receive(:slack_app).and_return(slack_app)
        allow(ServiceBot::Slack::FeatureConfigs).to receive(:new).with(params: { workspace_id: 'ABCD1234' }).and_return( double( call: FEATURE_CONFIGS ))
        allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).with(workspace_id: 'ABCD1234').and_return(workspace_resource)
        app_configs = ServiceBot::Slack::AppConfigs.new.call
        expect(app_configs["workspaces"].first.keys).to eq(%w[id name upgrade_available customize_url feature_configs])
      end
    end
  end
end
