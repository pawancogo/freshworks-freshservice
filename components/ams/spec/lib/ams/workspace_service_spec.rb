# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ams::WorkspaceService do
  include WorkspaceHelper

  describe '#create_workspace' do
    context 'when alert_management feature is not enabled' do

      before do
        @account.features.alert_management.destroy
      end

      it 'invokes CreateWorkspaceService and adds alert_management feature' do
        workspace_id = create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:it]).display_id
        allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return(workspace_data(workspace_id))
        Account.current.features.alert_management.create
        described_class.new.create_workspace({ workspace_id: workspace_id })
      end
    end

    context 'when alert_management feature is enabled' do
      it 'invokes CreateWorkspaceService and does not adds alert_management feature' do
        workspace_id = create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:it]).display_id
        allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return(workspace_data(workspace_id))
        expect(Account.current).not_to receive(:add_feature).with(:alert_management)
        described_class.new.create_workspace({ workspace_id: workspace_id })
      end
    end
  end

  describe '#sync_workspace' do
    it 'calls SyncAccountService and adds alert_management feature' do
      allow(Ams::SyncAccountService).to receive(:new).and_return(double(perform: nil))
      allow(Account.current).to receive(:features_included?).with(:alert_management).and_return(false)

      Account.current.features.alert_management.create
      described_class.new.sync_workspace({ workspace_id: rand(1...10) })
    end
  end

  describe '#delete_workspace' do
    it "returns response of delete workspace" do
      workspace_id = rand(1...10)
      allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return(true)
      described_class.new.delete_workspace({ workspace_id: workspace_id }).should be_eql true
      allow(Ams::ProxyService).to receive(:new).with({}, "/api/_/ams/channel/workspaces/#{workspace_id}", :DELETE, {workspace_id: workspace_id})
    end
  end

  describe '#update_workspace' do
    it "returns response of archive workspace" do
      allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return(true)
      described_class.new.update_workspace({ workspace_id: rand(1...10), state: Workspace::WORKSPACE_STATE[:archived] }).should be_eql true
    end
  end
end
