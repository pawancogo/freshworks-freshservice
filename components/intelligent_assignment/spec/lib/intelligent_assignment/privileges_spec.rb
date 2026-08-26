# frozen_string_literal: true

require 'spec_helper'

RSpec.describe IntelligentAssignment::Privileges, type: :integration do
  let(:account) { Account.current }
  let(:agent) { account.agents.first.user }
  let(:system_user) { account.system_user_from_cache }

  describe '.for' do
    context 'when user is nil' do
      it 'returns computed privileges for nil user (safe navigation)' do
        # When user is nil, user&.system_user? returns nil (falsy), so it continues
        # to compute_encoded_privilege_value which handles nil gracefully
        result = described_class.for(nil)
        expect(result).to be_a(String)
      end
    end

    context 'when user is system user' do
      it 'returns all privileges (then branch of system_user? check)' do
        expect(system_user.system_user?).to be true
        result = described_class.for(system_user)
        # all_privileges returns (2^privileges.size - 1).to_s
        expect(result).to be_a(String)
        expect(result.to_i).to be > 0
        # Should equal all_privileges
        expect(result).to eq(described_class.all_privileges)
      end
    end

    context 'when user is regular agent (not system user)' do
      it 'computes privileges based on user permissions (else branch of system_user? check)' do
        expect(agent.system_user?).to be false
        result = described_class.for(agent)
        expect(result).to be_a(String)
      end

      it 'uses workspace_id from options when provided' do
        workspace_id = Workspace.current&.display_id || 1
        result = described_class.for(agent, options: { workspace_id: workspace_id })
        expect(result).to be_a(String)
      end

      it 'uses empty options when Workspace.current is nil' do
        allow(Workspace).to receive(:current).and_return(nil)
        result = described_class.for(agent, options: {})
        expect(result).to be_a(String)
      end
    end
  end

  describe '.all_privileges' do
    it 'returns encoded value with all privileges enabled' do
      result = described_class.all_privileges
      expect(result).to be_a(String)
      # Should be 2^n - 1 where n is number of privileges
      expect(result.to_i).to be > 0
    end
  end

  describe '.compute_encoded_privilege_value' do
    it 'computes privilege bitmap for agent' do
      result = described_class.compute_encoded_privilege_value(agent)
      expect(result).to be_a(String)
    end

    it 'returns 0 when user has no privileges' do
      # Create a mock user with no privileges
      mock_user = double('User')
      allow(mock_user).to receive(:privilege?).and_return(false)
      result = described_class.compute_encoded_privilege_value(mock_user)
      expect(result).to eq('0')
    end
  end
end
