# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('components/service_bot/spec/helpers/ai_agent_factory')

RSpec.describe Cache::Memcache::AiAgentChannelMappingCache, type: :lib do
  include AiAgentFactory

  let(:account) { @account }
  let(:channel_type) { 'SLACK' }
  let(:channel_instance_id) { 'W123' }
  let(:cache_key) { MemcacheKeys.key(:ai_agents_deployed_on_channel_instance, "#{account.id}:#{channel_type}:#{channel_instance_id}") }
  let(:account_channel_key) { MemcacheKeys.key(:ai_agent_active_mapping_any_for_channel, "#{account.id}:#{channel_type}") }

  before do
    ActsAsTenant.current_tenant = account
    allow(Account).to receive(:current).and_return(account)
    RequestStore.store[Cache::Memcache::AiAgentChannelMappingCache::REQUEST_STORE_MEMO_KEY] = nil
  end

  describe '.active_agent_channel_instance_mapping_from_cache' do
    context 'when cache is empty and an active mapping exists' do
      let!(:ai_agent) { create_ai_agent(status: :active) }
      let!(:mapping) do
        m = AiAgentChannelMapping.new(
          account_id: account.id,
          ai_agent_id: ai_agent.id,
          channel: :SLACK,
          channel_instance_id: channel_instance_id,
          status: :active
        )
        m.save(validate: false)
        m
      end

      it 'fetches the active mapping from DB and caches it' do
        allow(MemcacheKeys).to receive(:fetch).and_call_original
        allow(MemcacheKeys).to receive(:fetch).with(cache_key) do |_key, &block|
          block.call
        end

        result = AiAgentChannelMapping.active_agent_channel_instance_mapping_from_cache(account.id, channel_type, channel_instance_id)
        expect(result).to eq(mapping)
      end
    end

    context 'when no active mapping exists' do
      it 'returns nil' do
        allow(MemcacheKeys).to receive(:fetch).with(cache_key) do |_key, &block|
          block.call
        end

        result = AiAgentChannelMapping.active_agent_channel_instance_mapping_from_cache(account.id, channel_type, channel_instance_id)
        expect(result).to be_nil
      end
    end

    context 'memoization via RequestStore' do
      it 'does not call MemcacheKeys.fetch on second call within same request' do
        call_count = 0
        allow(MemcacheKeys).to receive(:fetch).with(cache_key) do |_key, &block|
          call_count += 1
          block.call
        end

        first = AiAgentChannelMapping.active_agent_channel_instance_mapping_from_cache(account.id, channel_type, channel_instance_id)
        second = AiAgentChannelMapping.active_agent_channel_instance_mapping_from_cache(account.id, channel_type, channel_instance_id)

        expect(call_count).to eq(1)
        expect(first).to equal(second)
      end
    end
  end

  describe '.clear_active_agent_channel_instance_mapping_from_cache' do
    it 'deletes from MemcacheKeys and clears RequestStore memo' do
      memo = { cache_key => double('mapping'), account_channel_key => true }
      RequestStore.store[Cache::Memcache::AiAgentChannelMappingCache::REQUEST_STORE_MEMO_KEY] = memo

      allow(MemcacheKeys).to receive(:delete_from_cache)

      AiAgentChannelMapping.clear_active_agent_channel_instance_mapping_from_cache(account.id, channel_type, channel_instance_id)

      expect(MemcacheKeys).to have_received(:delete_from_cache).with(cache_key)
      expect(MemcacheKeys).to have_received(:delete_from_cache).with(account_channel_key)
      expect(memo).not_to have_key(cache_key)
      expect(memo).not_to have_key(account_channel_key)
    end

    it 'handles nil RequestStore memo gracefully' do
      RequestStore.store[Cache::Memcache::AiAgentChannelMappingCache::REQUEST_STORE_MEMO_KEY] = nil

      allow(MemcacheKeys).to receive(:delete_from_cache)

      expect do
        AiAgentChannelMapping.clear_active_agent_channel_instance_mapping_from_cache(account.id, channel_type, channel_instance_id)
      end.not_to raise_error

      expect(MemcacheKeys).to have_received(:delete_from_cache).with(cache_key)
      expect(MemcacheKeys).to have_received(:delete_from_cache).with(account_channel_key)
    end
  end

  describe 'cache key format' do
    it 'generates correct key from account_id, channel_type, and channel_instance_id' do
      expected = "v1/AI_AGENTS_DEPLOYED_CH:#{account.id}:SLACK:W123"
      expect(cache_key).to eq(expected)
    end
  end
end
