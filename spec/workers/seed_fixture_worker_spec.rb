# frozen_string_literal: true

require 'spec_helper'

RSpec.describe SeedFixtureWorker, type: :worker do
  describe '#perform' do
    let(:account) { @account }
    let(:user) { add_agent(@account) }
    let(:workspace) { @account.workspaces.first }
    let(:args) { { entity: :account, current_account_id: account.id, current_workspace_id: workspace.display_id } }

    before do
      allow(Seeds::FixtureHandler).to receive(:seed_all)
    end

    it 'calls Seeds::FixtureHandler.seed_all with the correct entity' do
      expect(Seeds::FixtureHandler).to receive(:seed_all).with(:account)
      described_class.new.perform(args)
    end

    it 'sets the current account, user, and workspace' do
      described_class.new.perform(args)
      expect(Account.current).to eq(account)
      expect(Workspace.current).to eq(workspace)
    end

    it 'handles if workspace from cache is not set' do
      args = { entity: :account, current_account_id: account.id, current_workspace_id: 0 }
      allow(Account.current).to receive(:workspaces_from_cache_by_display_ids).and_return({})
      described_class.new.perform(args)
      expect(Account.current).to eq(account)
    end
  end
end
