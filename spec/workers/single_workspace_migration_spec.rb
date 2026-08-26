# frozen_string_literal: true
require 'spec_helper'

RSpec.describe SingleWorkspaceMigration, type: :worker do
  include WorkspaceHelper

  let(:worker) { described_class.new }

  before_all do
    @primary_ws = Workspace.primary_workspace
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
  end

  before do
    worker.instance_variable_set(:@account, @account)
  end

  describe '#migrate_agents_to_primary_workspace' do
    let(:agent1) { double('Agent1', user: double('User1', id: 1, workspace_privileges: workspace_privileges1)) }
    let(:agent2) { double('Agent2', user: double('User2', id: 2, workspace_privileges: workspace_privileges2)) }
    let(:workspace_privileges1) { double('WorkspacePrivileges1') }
    let(:workspace_privileges2) { double('WorkspacePrivileges2') }
    let(:workspace_privilege1) { double('WorkspacePrivilege1', save: true) }
    let(:workspace_privilege2) { double('WorkspacePrivilege2', save: true) }

    context 'when primary workspace exists' do
      before do
        allow(@account).to receive(:all_agents_except_specific_workspace_belonging).with(@primary_ws&.display_id).and_return([agent1, agent2])
        allow(workspace_privileges1).to receive(:new).with({ user_id: 1, workspace_id: @primary_ws&.display_id }).and_return(workspace_privilege1)
        allow(workspace_privileges2).to receive(:new).with({ user_id: 2, workspace_id: @primary_ws&.display_id }).and_return(workspace_privilege2)
      end

      it 'grants all agents access to primary workspace' do
        expect(workspace_privilege1).to receive(:save)
        expect(workspace_privilege2).to receive(:save)
        expect(workspace_privileges1).to receive(:new).with({ user_id: 1, workspace_id: @primary_ws&.display_id })
        expect(workspace_privileges2).to receive(:new).with({ user_id: 2, workspace_id: @primary_ws&.display_id })
        worker.migrate_agents_to_primary_workspace
      end
    end

    context 'when primary workspace is nil' do
      before do
        allow(Workspace).to receive(:primary_workspace).and_return(nil)
        allow(@account).to receive(:all_agents_except_specific_workspace_belonging).with(nil).and_return([])
      end

      it 'handles nil primary workspace gracefully' do
        expect { worker.migrate_agents_to_primary_workspace }.not_to raise_error
      end
    end

    context 'when no agents need migration' do
      before do
        allow(@account).to receive(:all_agents_except_specific_workspace_belonging).with(@primary_ws&.display_id).and_return([])
      end

      it 'handles empty agent list gracefully' do
        expect { worker.migrate_agents_to_primary_workspace }.not_to raise_error
      end
    end

    context 'when workspace privilege save fails' do
      before do
        allow(@account).to receive(:all_agents_except_specific_workspace_belonging).with(@primary_ws&.display_id).and_return([agent1])
        allow(workspace_privileges1).to receive(:new).with({ user_id: 1, workspace_id: @primary_ws&.display_id }).and_return(workspace_privilege1)
        allow(workspace_privilege1).to receive(:save).and_return(false)
      end

      it 'continues processing despite save failures' do
        expect { worker.migrate_agents_to_primary_workspace }.not_to raise_error
        expect(workspace_privilege1).to have_received(:save)
      end
    end
  end
end
