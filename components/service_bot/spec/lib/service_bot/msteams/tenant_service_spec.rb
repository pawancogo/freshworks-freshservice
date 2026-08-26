# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Msteams::TenantService, type: :helper do
  before(:each) do
    @account.make_current
  end

  let(:tenant_id1) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
  let(:tenant_id2) { 'c12f95bc-0e41-4484-8c72-cc51098e9731' }
  let(:slack_ws_id1) { 'HJK1234KKE33' }
  let(:slack_ws_id2) { 'HJK1234KK445' }

  describe '#tenants' do
    let(:user_email) { 'mohammed.ajmal@test.com' }

    context 'when user has access to multiple MS Teams tenants' do
      it 'returns tenant resources for all accessible tenants' do
        realm_workspace_ids = [
          { 'realm' => 'ms_teams', 'realm_workspace_id' => tenant_id1 },
          { 'realm' => 'ms_teams', 'realm_workspace_id' => tenant_id2 },
          { 'realm' => 'slack', 'realm_workspace_id' => slack_ws_id1 }
        ]
        workspaces_action = instance_double(ServiceBot::Actions::Workspaces)
        allow(ServiceBot::Actions::Workspaces).to receive(:new).with(params: { user_email: user_email }).and_return(workspaces_action)
        allow(workspaces_action).to receive(:realm_workspace_ids).and_return(realm_workspace_ids)
        tenant_resources = [double('TenantResource1'), double('TenantResource2')]
        expect(ServiceBot::Msteams::TenantResource).to receive(:where).with(tenant_ids: [tenant_id1, tenant_id2]).and_return(tenant_resources)
        service = ServiceBot::Msteams::TenantService.new(params: { user_email: user_email })
        expect(service.tenants).to eq(tenant_resources)
      end
    end

    context 'when user has no MS Teams tenants' do
      it 'returns empty array when user has no ms_teams realm workspaces' do
        realm_workspace_ids = [
          { 'realm' => 'slack', 'realm_workspace_id' => slack_ws_id1 },
          { 'realm' => 'slack', 'realm_workspace_id' => slack_ws_id2 }
        ]
        workspaces_action = instance_double(ServiceBot::Actions::Workspaces)
        allow(ServiceBot::Actions::Workspaces).to receive(:new).with(params: { user_email: user_email }).and_return(workspaces_action)
        allow(workspaces_action).to receive(:realm_workspace_ids).and_return(realm_workspace_ids)
        expect(ServiceBot::Msteams::TenantResource).to receive(:where).with(tenant_ids: []).and_return([])
        service = ServiceBot::Msteams::TenantService.new(params: { user_email: user_email })
        expect(service.tenants).to eq([])
      end
    end

    context 'when realm_workspace_ids is empty' do
      it 'returns empty tenant resources when no workspace ids exist' do
        workspaces_action = instance_double(ServiceBot::Actions::Workspaces)
        allow(ServiceBot::Actions::Workspaces).to receive(:new).with(params: { user_email: user_email }).and_return(workspaces_action)
        allow(workspaces_action).to receive(:realm_workspace_ids).and_return([])
        expect(ServiceBot::Msteams::TenantResource).to receive(:where).with(tenant_ids: []).and_return([])
        service = ServiceBot::Msteams::TenantService.new(params: { user_email: user_email })
        expect(service.tenants).to eq([])
      end
    end
  end

  describe '#tenant_ids' do
    let(:user_email) { 'test@example.com' }

    it 'filters and extracts MS Teams tenant IDs from realm workspace list' do
      realm_workspace_ids = [
        { 'realm' => 'ms_teams', 'realm_workspace_id' => tenant_id1 },
        { 'realm' => 'ms_teams', 'realm_workspace_id' => tenant_id2 },
        { 'realm' => 'slack', 'realm_workspace_id' => slack_ws_id1 }
      ]
      workspaces_action = instance_double(ServiceBot::Actions::Workspaces)
      allow(ServiceBot::Actions::Workspaces).to receive(:new).with(params: { user_email: user_email }).and_return(workspaces_action)
      allow(workspaces_action).to receive(:realm_workspace_ids).and_return(realm_workspace_ids)
      allow(ServiceBot::Msteams::TenantResource).to receive(:where).and_return([])
      service = ServiceBot::Msteams::TenantService.new(params: { user_email: user_email })
      tenant_ids = service.send(:tenant_ids)
      expect(tenant_ids).to contain_exactly(tenant_id1, tenant_id2)
    end
  end

  describe '#realm_workspace_ids' do
    let(:user_email) { 'test@example.com' }

    it 'fetches realm workspace IDs from Freshchannel via Workspaces action' do
      realm_data = [
        { 'realm' => 'ms_teams', 'realm_workspace_id' => tenant_id1 }
      ]
      workspaces_action = instance_double(ServiceBot::Actions::Workspaces)
      expect(ServiceBot::Actions::Workspaces).to receive(:new).with(params: { user_email: user_email }).and_return(workspaces_action)
      expect(workspaces_action).to receive(:realm_workspace_ids).and_return(realm_data)
      allow(ServiceBot::Msteams::TenantResource).to receive(:where).and_return([])
      service = ServiceBot::Msteams::TenantService.new(params: { user_email: user_email })
      expect(service.send(:realm_workspace_ids)).to eq(realm_data)
    end
  end
end
