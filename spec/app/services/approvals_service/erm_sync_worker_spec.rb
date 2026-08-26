# frozen_string_literal: true

require 'spec_helper'

describe ApprovalsService::ErmSyncWorker do
  describe 'enqueue' do
    let(:primary_workspace) { @account.workspaces.find_by(display_id: Workspace.primary_workspace_display_id) }

    before do
      allow(Account).to receive(:current).and_return(@account)
      allow(Workspace).to receive(:current).and_return(primary_workspace)
    end

    it 'should enqueue worker and increase job size' do
      expect { described_class.enqueue({ feature: [:parallel_approvals], level: 'account', account_id: @account.id }) }.to change(described_class.jobs, :size).by(1)
    end

    it 'should global enqueue worker and increase job size' do
      expect { described_class.enqueue({ feature: [:parallel_approvals], level: 'plan', plans: ['pro'] }) }.to change(described_class.jobs, :size).by(1)
    end

    it 'should enqueue and execute perform' do
      expect_any_instance_of(ApprovalsService::ErmEnablementService).to receive(:perform)
      Sidekiq::Testing.inline! do
        described_class.enqueue({ feature: [:parallel_approvals], level: 'account', account_id: @account.id })
      end
    end
  end
end
