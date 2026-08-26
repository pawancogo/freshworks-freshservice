# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Workspace, type: :model do
  describe '#workspace_state_changed?' do
    it 'returns true when state was changed' do
      workspace = @account.workspaces.first
      allow(workspace).to receive(:previous_changes).and_return(state: [Workspace::ACTIVE_STATE, Workspace::ARCHIVED_STATE])
      expect(workspace.send(:workspace_state_changed?)).to be true
    end

    it 'returns false when state was not changed' do
      workspace = @account.workspaces.first
      allow(workspace).to receive(:previous_changes).and_return('name' => %w[old new])
      expect(workspace.send(:workspace_state_changed?)).to be false
    end
  end

  describe '#clear_user_acl_for_account' do
    it 'calls Cache::Memcache::UserAclProperties.clear_all_for_account with workspace account' do
      workspace = @account.workspaces.first
      expect(Cache::Memcache::UserAclProperties).to receive(:clear_all_for_account).with(workspace.account)
      workspace.send(:clear_user_acl_for_account)
    end
  end
end
