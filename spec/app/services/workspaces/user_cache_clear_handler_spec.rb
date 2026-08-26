# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Workspaces::UserCacheClearHandler, type: :service do
  describe '#call' do
    before do
      allow_any_instance_of(Account).to receive_message_chain(:all_users, :where, :find_each).and_yield(@agent)
    end

    it 'clears the user cache' do
      expect(@agent).to receive(:clear_privileged_workspaces_cache)
      expect(@agent).to receive(:clear_workspace_privileges_from_cache)
      expect(@agent).to receive(:clear_unaccessible_workspace_cache)
      expect(@agent).to receive(:clear_privilege_groups_esm_cache)
      described_class.call
    end
  end
end
