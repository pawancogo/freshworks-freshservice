# frozen_string_literal: true
require "#{ROOT}/lib/agent_availability/job_status_tracker"
RSpec.describe AgentAvailability::JobStatusTracker, type: :unit do
  let(:time_score) { '123456' }
  let(:shard) { 'shard_1' }
  let(:account_id) { 42 }
  let(:shard_key) { "AGENT_AVAILABILITY_PROCESSED_SHARDS_#{time_score}" }
  let(:account_key) { "#{shard}_WORKDAY_AVAILABILITY_ON_ACCOUNTS_#{time_score}" }

  before do
    stub_const('Redis::RedisKeys', Module.new)
    stub_const('BaseRedis', Class.new)
    stub_const('Redis::RedisKeys::AGENT_AVAILABILITY_PROCESSED_SHARDS', "AGENT_AVAILABILITY_PROCESSED_SHARDS_%{score}")
    stub_const('Redis::RedisKeys::WORKDAY_AVAILABILITY_ON_ACCOUNTS', "%{shard_name}_WORKDAY_AVAILABILITY_ON_ACCOUNTS_%{score}")
    stub_const('Redis::RedisKeys::WORKDAY_AVAILABILITY_OFF_ACCOUNTS', "%{shard_name}_WORKDAY_AVAILABILITY_OFF_ACCOUNTS_%{score}")
    stub_const('Redis::RedisKeys::HOLIDAY_AVAILABILITY_ON_ACCOUNTS', "%{shard_name}_HOLIDAY_AVAILABILITY_ON_ACCOUNTS_%{score}")
    stub_const('Redis::RedisKeys::HOLIDAY_AVAILABILITY_OFF_ACCOUNTS', "%{shard_name}_HOLIDAY_AVAILABILITY_OFF_ACCOUNTS_%{score}")
  end

  describe '#shard_already_processed?' do
    it 'checks if shard exists in the Redis set' do
      expect(BaseRedis).to receive(:sismember?).with(shard_key, shard)
      described_class.shard_already_processed?(time_score, shard)
    end
  end

  describe '#mark_shard_as_processed' do
    context 'when expiry is not set' do
      before { allow(BaseRedis).to receive(:get_expiry).with(shard_key).and_return(-1) }

      it 'adds shard to the set and sets expiry' do
        expect(BaseRedis).to receive(:sadd).with(shard_key, shard)
        expect(BaseRedis).to receive(:set_expiry).with(shard_key, 300)
        described_class.mark_shard_as_processed(time_score, shard)
      end
    end

    context 'when expiry is already set' do
      before { allow(BaseRedis).to receive(:get_expiry).with(shard_key).and_return(100) }

      it 'adds shard to the set and does not set expiry' do
        expect(BaseRedis).to receive(:sadd).with(shard_key, shard)
        expect(BaseRedis).not_to receive(:set_expiry)
        described_class.mark_shard_as_processed(time_score, shard)
      end
    end
  end

  describe '#batch_already_processed?' do
    it 'returns true if account_id is less than last processed account' do
      allow(BaseRedis).to receive(:get_key).with(account_key).and_return('100')
      expect(described_class.batch_already_processed?(account_key, 42)).to be true
    end

    it 'returns false if account_id is not less than last processed account' do
      allow(BaseRedis).to receive(:get_key).with(account_key).and_return('40')
      expect(described_class.batch_already_processed?(account_key, 42)).to be false
    end
  end

  describe '#update_last_processed_account' do
    context 'when expiry is not set' do
      before { allow(BaseRedis).to receive(:get_expiry).with(account_key).and_return(-1) }

      it 'sets account ID and expiry' do
        expect(BaseRedis).to receive(:set_key).with(account_key, account_id)
        expect(BaseRedis).to receive(:set_expiry).with(account_key, 300)
        described_class.update_last_processed_account(account_key, account_id)
      end
    end

    context 'when expiry is already set' do
      before { allow(BaseRedis).to receive(:get_expiry).with(account_key).and_return(100) }

      it 'sets account ID but does not update expiry' do
        expect(BaseRedis).to receive(:set_key).with(account_key, account_id)
        expect(BaseRedis).not_to receive(:set_expiry)
        described_class.update_last_processed_account(account_key, account_id)
      end
    end
  end

  describe '#last_processed_account_key' do
    shared_examples 'redis key builder' do |day_type, type, expected_format|
      it "builds key for #{day_type}, #{type}" do
        result = described_class.last_processed_account_key(day_type, type, shard, time_score)
        expect(result).to eq(expected_format)
      end
    end

    include_examples 'redis key builder', 'workday', :on,  "shard_1_WORKDAY_AVAILABILITY_ON_ACCOUNTS_123456"
    include_examples 'redis key builder', 'workday', :off, "shard_1_WORKDAY_AVAILABILITY_OFF_ACCOUNTS_123456"
    include_examples 'redis key builder', 'holiday', :on,  "shard_1_HOLIDAY_AVAILABILITY_ON_ACCOUNTS_123456"
    include_examples 'redis key builder', 'holiday', :off, "shard_1_HOLIDAY_AVAILABILITY_OFF_ACCOUNTS_123456"
  end
end
