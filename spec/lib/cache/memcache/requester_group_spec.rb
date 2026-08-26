# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Cache::Memcache::RequesterGroup, type: :helper do
  include Itil::RequesterGroupHelper
  include UsersHelper

  let(:account) { Account.current }

  describe '#members_count_from_cache' do
    it 'fetches and memoizes requester group mappings count' do
      requester_group = add_manual_requester_group(account, name_prefix: 'cache_rg_')
      requester = add_new_user(account)
      Itil::RequesterGroupMapping.create!(account_id: account.id, group_id: requester_group.id, requester_id: requester.id)

      cache_key = MemcacheKeys.multi_key(:requester_group_members_count, account.id, requester_group.id)
      expect(MemcacheKeys).to receive(:fetch).with(cache_key).and_call_original

      expect(requester_group.members_count_from_cache).to eq(1)
      expect(requester_group.members_count_from_cache).to eq(1)
    end
  end

  describe '#clear_members_count_cache' do
    it 'clears instance variable and memcache key' do
      requester_group = add_manual_requester_group(account, name_prefix: 'clear_rg_')
      cache_key = MemcacheKeys.multi_key(:requester_group_members_count, account.id, requester_group.id)
      requester_group.instance_variable_set(:@_members_count, 4)

      expect(MemcacheKeys).to receive(:delete_from_cache).with(cache_key)
      requester_group.clear_members_count_cache

      expect(requester_group.instance_variable_get(:@_members_count)).to be_nil
    end
  end
end
