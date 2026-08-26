# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::Slack::WorkspacesService do

  describe '#call' do
    context 'when slack_app is installed' do
      it 'renders workspace list' do
        workspace_response = {
          workspaces: [
           {
             id: 'ABCD1234',
             name: 'Test Workspace 1'
           }
          ]
        }.with_indifferent_access
        realm_workspace_ids = [
          { 'realm' => 'slack', 'realm_workspace_id' => 'ABCD1234' },
          { 'realm' => 'other', 'realm_workspace_id' => 'ABCD1235' }
        ]
        workspace_service = ServiceBot::Slack::WorkspacesService.new(params: {})
        slack_app = instance_double(Integrations::InstalledApplication)
        integrated_resources =
          double(
            Integrations::IntegratedResource,
            remote_integratable_id: 'ABCD1234',
            workspace_name: 'Test Workspace 1'
          )
        allow(Account.current).to receive(:slack_app).and_return(slack_app)
        allow(ServiceBot::Slack::WorkspaceResource).to receive(:where)
          .with(workspace_ids: ['ABCD1234'])
          .and_return([integrated_resources])
        allow(ServiceBot::Actions::Workspaces).to receive(:new).with(params: {}).and_return(double('ServiceBot::Actions::Workspaces', realm_workspace_ids: realm_workspace_ids))
        expect(workspace_service.call).to eq(workspace_response)
      end
    end

    context 'when slack_app is not_installed' do
      it 'renders empty array' do
        workspace_service = ServiceBot::Slack::WorkspacesService.new(params: {})
        allow(ServiceBot::Slack::WorkspaceResource).to receive(:where)
          .with(workspace_ids: [])
          .and_return([])
        allow(ServiceBot::Actions::Workspaces).to receive(:new).with(params: {}).and_return(double('ServiceBot::Actions::Workspaces', realm_workspace_ids: []))
        expect(workspace_service.call["workspaces"]).to eq([])
      end
    end
  end
end
