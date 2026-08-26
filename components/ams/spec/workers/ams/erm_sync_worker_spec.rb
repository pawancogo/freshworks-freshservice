# frozen_string_literal: true

require_relative '../../spec_helper'

describe Ams::ErmSyncWorker do
  describe 'enqueue' do
    it 'should enqueue worker and increase job size' do
      allow(Account).to receive(:current).and_return(@account)
      primary_workspace = @account.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      allow(Workspace).to receive(:current).and_return(primary_workspace)
      described_class.enqueue({ feature: [:alert_automator], level: 'account', account_id: @account.id })
      expect { described_class.enqueue }.to change(described_class.jobs, :size).by(1)
    end

    it 'should global enqueue worker and increase job size' do
      allow(Account).to receive(:current).and_return(@account)
      primary_workspace = @account.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      allow(Workspace).to receive(:current).and_return(primary_workspace)
      described_class.global_enqueue({ feature: [:alert_automator], level: 'plan', plans: ['pro'] })
      expect { described_class.global_enqueue }.to change(described_class.jobs, :size).by(1)
    end
  end

  describe '#calling account delete worker' do
    it 'should call account delete service' do
      expect_any_instance_of(Ams::ErmEnablementService).to receive(:initialize).once.and_return('')
      expect_any_instance_of(Ams::ErmEnablementService).to receive(:perform).once.and_return('')
      described_class.new.perform({ feature: [:alert_automator], level: 'account', account_id: @account.id })
    end
  end
end
