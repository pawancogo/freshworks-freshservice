# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Cache::Memcache::UserAclProperties, type: :lib do
  let(:account) { @account }
  let(:user) { account.technicians.first }
  let(:cache_key) { MemcacheKeys.multi_key(:user_acl_properties, account.id, user.id) }

  before do
    allow(Rails.logger).to receive(:warn)
    allow(Rails.logger).to receive(:info)
    ActsAsTenant.current_tenant = account
    allow(Account).to receive(:current).and_return(account)
  end

  describe '.clear_all_for_account' do
    it 'deletes cache for each user in the account' do
      user_ids = [1, 2, 3]
      allow(account).to receive_message_chain(:all_users, :ids).and_return(user_ids)

      user_ids.each do |user_id|
        key = MemcacheKeys.multi_key(:user_acl_properties, account.id, user_id)
        expect(MemcacheKeys).to receive(:delete_from_cache).with(key)
      end

      Cache::Memcache::UserAclProperties.clear_all_for_account(account)
    end

    it 'handles empty user list' do
      allow(account).to receive_message_chain(:all_users, :ids).and_return([])
      expect(MemcacheKeys).not_to receive(:delete_from_cache)
      Cache::Memcache::UserAclProperties.clear_all_for_account(account)
    end
  end

  describe '#user_acl_properties_from_cache' do
    context 'when cache does not exist' do
      it 'fetches and caches user ACL properties with correct expiry' do
        expected_props = { requester: true, group_ids: [], department_ids: [], requestor_groups_ids: [], workspace_ids: ['ws1'] }
        allow(user).to receive(:build_user_acl_properties).and_return(expected_props)

        expect(MemcacheKeys).to receive(:fetch).with(cache_key, Cache::Memcache::UserAclProperties::USER_ACL_CACHE_EXPIRY) do |_key, _expiry, &block|
          block.call
        end

        result = user.user_acl_properties_from_cache

        expect(result).to eq(expected_props)
        expect(result).to include(:requester, :group_ids, :department_ids, :requestor_groups_ids, :workspace_ids)
      end

      it 'memoizes result in instance variable' do
        call_count = 0
        allow(MemcacheKeys).to receive(:fetch) do |_key, _expiry, &block|
          call_count += 1
          block.call
        end
        allow(user).to receive(:build_user_acl_properties).and_return({ requester: true, group_ids: [], department_ids: [], requestor_groups_ids: [], workspace_ids: [] })

        first = user.user_acl_properties_from_cache
        second = user.user_acl_properties_from_cache

        expect(call_count).to eq(1)
        expect(first).to equal(second)
      end
    end

    context 'when cache exists' do
      let(:cached_properties) do
        {
          requester: true,
          group_ids: [1, 2],
          department_ids: [3],
          requestor_groups_ids: [4],
          workspace_ids: %w[ws1 ws2]
        }
      end

      it 'returns cached value without calling build_user_acl_properties' do
        allow(MemcacheKeys).to receive(:fetch).with(cache_key, anything).and_return(cached_properties)
        expect(user).not_to receive(:build_user_acl_properties)

        result = user.user_acl_properties_from_cache
        expect(result).to eq(cached_properties)
      end
    end
  end

  describe '#clear_user_acl_properties_cache' do
    it 'deletes from memcache and removes instance variable' do
      allow(MemcacheKeys).to receive(:fetch).and_return({ requester: true, group_ids: [], department_ids: [], requestor_groups_ids: [], workspace_ids: [] })
      user.user_acl_properties_from_cache
      expect(user.instance_variable_defined?(:@user_acl_properties_from_cache)).to be true

      expect(MemcacheKeys).to receive(:delete_from_cache).with(cache_key)
      user.clear_user_acl_properties_cache

      expect(user.instance_variable_defined?(:@user_acl_properties_from_cache)).to be false
    end

    it 'handles case when instance variable was never set' do
      expect(MemcacheKeys).to receive(:delete_from_cache).with(cache_key)
      expect { user.clear_user_acl_properties_cache }.not_to raise_error
    end
  end

  describe 'build_user_acl_properties (private)' do
    before do
      allow(MemcacheKeys).to receive(:fetch) do |_key, _expiry, &block|
        block.call
      end
    end

    it 'returns correct structure for agent user' do
      allow(user).to receive(:customer?).and_return(false)
      allow(user).to receive(:agent?).and_return(true)
      allow(user).to receive(:agent_group_ids).and_return([10, 20])
      allow(user).to receive(:department_ids).and_return([30])
      allow(user).to receive(:requester_group_ids).and_return([40])
      allow(user).to receive(:permissible_workspace_ids).and_return(%w[ws-a ws-b])

      result = user.user_acl_properties_from_cache

      expect(result[:requester]).to be false
      expect(result[:group_ids]).to eq([10, 20])
      expect(result[:department_ids]).to eq([30])
      expect(result[:requestor_groups_ids]).to eq([40])
      expect(result[:workspace_ids]).to include(1, 'ws-a', 'ws-b')
      expect(result[:workspace_ids].uniq).to eq(result[:workspace_ids])
    end

    it 'returns correct structure for requester user' do
      workspaces_relation = double('workspaces_relation')
      active_workspaces_relation = double('active_workspaces_relation')

      allow(user).to receive(:account).and_return(account)
      allow(account).to receive(:workspaces).and_return(workspaces_relation)
      allow(workspaces_relation).to receive(:active_workspaces).and_return(active_workspaces_relation)
      allow(active_workspaces_relation).to receive(:pluck).with(:display_id).and_return(%w[d1 d2])

      allow(user).to receive(:customer?).and_return(true)
      allow(user).to receive(:agent?).and_return(false)
      allow(user).to receive(:agent_group_ids).and_return([])
      allow(user).to receive(:department_ids).and_return([30])
      allow(user).to receive(:requester_group_ids).and_return([40])

      result = user.user_acl_properties_from_cache

      expect(result[:requester]).to be true
      expect(result[:workspace_ids]).to include(1, 'd1', 'd2')
    end
  end
end
