# frozen_string_literal: true

require 'spec_helper'

describe DomainMappingSync do
  let(:args) do
    {
      domain_to_update: 'domain',
      message: {
        domain: 'domain',
        from_region: 'us',
        to_region: 'euc',
      },
      to_region: 'euc'
    }
  end

  context 'when sync_status is 1' do
    it 'deletes the key from Redis' do
      args[:verification] = true
      sync_key = Redis::RedisKeys::DOMAIN_MAPPING_SYNC % { from_region: 'us', to_region: 'euc', domain: 'domain' }
      BaseRedis.set_key(sync_key, '1')
      expect(BaseRedis).to receive(:remove_key).with(sync_key).and_return(1)
      DomainMappingSync.new.perform(args)
    end
  end

  context 'when sync_status is not 1' do
    it 'publishes to Redis and enqueues a Sidekiq job' do
      args[:verification] = true
      BaseRedis.set_key(args[:key], '0')
      allow($redis_other_regions).to receive(:[]).and_return($redis_others)
      allow(EnvHelper).to receive(:ci?).and_return(false)
      args[:message][:key] = Redis::RedisKeys::DOMAIN_MAPPING_SYNC % { from_region: 'us', to_region: 'euc', domain: 'domain' }
      args[:message][:set] = Redis::RedisKeys::DOMAIN_MAPPINGS
      expect($redis_others).to receive(:publish).with(Redis::RedisKeys::DOMAIN_SYNC_CHANNEL, args[:message].to_json)
      expect(GlobalSidekiqWorker).to receive(:enqueue_in).with(DomainMapping::SYNC_VERIFICATION_TIME, DomainMappingSync, args)
      DomainMappingSync.new.perform(args)
    end
  end

  context 'when verification is false' do
    it 'publishes to Redis and enqueues a Sidekiq job' do
      allow(EnvHelper).to receive(:ci?).and_return(true)
      allow($redis_other_regions).to receive(:[]).and_return($redis_others)
      args[:verification] = false
      args[:message][:key] = Redis::RedisKeys::DOMAIN_MAPPING_SYNC % { from_region: 'us', to_region: 'euc', domain: 'domain' }
      args[:message][:set] = Redis::RedisKeys::DOMAIN_MAPPINGS
      expect(BaseRedis).to receive(:set_key).with(args[:message][:key], 0)
      expect($redis_others).to receive(:publish).with(Redis::RedisKeys::DOMAIN_SYNC_CHANNEL, args[:message].to_json)
      DomainMappingSync.new.perform(args)
    end
  end

  context 'when an exception occurs' do
    it 'logs the error message' do
      BaseRedis.set_key(args[:key], '0')
      allow($redis_other_regions).to receive(:[]).and_return($redis_others)
      args[:message][:key] = Redis::RedisKeys::DOMAIN_MAPPING_SYNC % { from_region: 'us', to_region: 'euc', domain: 'domain' }
      args[:message][:set] = Redis::RedisKeys::DOMAIN_MAPPINGS
      allow($redis_others).to receive(:publish).with(Redis::RedisKeys::DOMAIN_SYNC_CHANNEL, args[:message].to_json).and_raise(StandardError, 'Something went wrong')
      expect(Rails.logger).to receive(:error)
      DomainMappingSync.new.perform(args)
    end
  end
end
