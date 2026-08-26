# frozen_string_literal: true

require_relative '../../spec_helper'

describe StatusPage::ErmSyncWorker do
  describe 'enqueue' do
    let(:primary_workspace) { @account.workspaces.find_by(display_id: Workspace.primary_workspace_display_id) }

    before do
      allow(Account).to receive(:current).and_return(@account)
      allow(Workspace).to receive(:current).and_return(primary_workspace)
    end

    it 'should enqueue worker and increase job size' do
      expect { described_class.enqueue({ feature: [:status_page_flags], level: 'account', account_id: @account.id }) }.to change(described_class.jobs, :size).by(1)
    end

    it 'should global enqueue worker and increase job size' do
      expect { described_class.enqueue({ feature: [:status_page_flags], level: 'plan', plans: ['pro'] }) }.to change(described_class.jobs, :size).by(1)
    end
  end
end
