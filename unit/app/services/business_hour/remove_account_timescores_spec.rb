# frozen_string_literal: true
require "#{ROOT}/app/services/business_hour/remove_account_timescores"
RSpec.describe BusinessHour::RemoveAccountTimescores, type: :unit do
  let(:account_id) { 1 }
  let(:shard_name) { 'shard_1' }
  let(:redis_util) { double('RedisUtil') }
  let(:service) { described_class.new(account_id: account_id, shard_name: shard_name, redis_util: redis_util) }

  let(:redis_keys) do
    [
      "#{shard_name}_BUSINESS_HOUR_ON",
      "#{shard_name}_BUSINESS_HOUR_OFF",
      "#{shard_name}_FULLWEEK_BUSINESS_HOUR_HOLIDAY_ON",
      "#{shard_name}_FULLWEEK_BUSINESS_HOUR_HOLIDAY_OFF"
    ]
  end

  before do
    stub_const('Redis::RedisKeys::BUSINESS_HOUR_ON', '%{shard_name}_BUSINESS_HOUR_ON')
    stub_const('Redis::RedisKeys::BUSINESS_HOUR_OFF', '%{shard_name}_BUSINESS_HOUR_OFF')
    stub_const('Redis::RedisKeys::FULLWEEK_BUSINESS_HOUR_HOLIDAY_ON', '%{shard_name}_FULLWEEK_BUSINESS_HOUR_HOLIDAY_ON')
    stub_const('Redis::RedisKeys::FULLWEEK_BUSINESS_HOUR_HOLIDAY_OFF', '%{shard_name}_FULLWEEK_BUSINESS_HOUR_HOLIDAY_OFF')
    allow(service).to receive(:redis_keys).and_return([
      '%{shard_name}_BUSINESS_HOUR_ON',
      '%{shard_name}_BUSINESS_HOUR_OFF',
      '%{shard_name}_FULLWEEK_BUSINESS_HOUR_HOLIDAY_ON',
      '%{shard_name}_FULLWEEK_BUSINESS_HOUR_HOLIDAY_OFF'
    ])
  end

  describe '#call' do
    context 'when redis contains members matching the account' do
      it 'removes only members that belong to the account for each redis key' do
        redis_keys.each do |redis_key|
          members = ['1:2:1', '1:2:2', '2:2:1']
          expect(redis_util).to receive(:fetch_members).with(redis_key).and_return(members)
          expect(redis_util).to receive(:remove).with(redis_key, ['1:2:1', '1:2:2'])
        end

        service.call
      end
    end

    context 'when redis contains no matching members for account' do
      it 'does not call remove for any redis key' do
        redis_keys.each do |redis_key|
          members = ['2:2:1']
          expect(redis_util).to receive(:fetch_members).with(redis_key).and_return(members)
          expect(redis_util).not_to receive(:remove).with(redis_key, anything)
        end

        service.call
      end
    end

    context 'when redis fetch_members returns empty array' do
      it 'does not call remove if fetch_members returns an empty array' do
        redis_keys.each do |redis_key|
          expect(redis_util).to receive(:fetch_members).with(redis_key).and_return([])
          expect(redis_util).not_to receive(:remove).with(redis_key, anything)
        end

        service.call
      end
    end
  end

  describe '#redis_keys' do
    it 'returns all expected redis key templates with shard_name placeholder' do
      expected_keys = [
        Redis::RedisKeys::BUSINESS_HOUR_ON,
        Redis::RedisKeys::BUSINESS_HOUR_OFF,
        Redis::RedisKeys::FULLWEEK_BUSINESS_HOUR_HOLIDAY_ON,
        Redis::RedisKeys::FULLWEEK_BUSINESS_HOUR_HOLIDAY_OFF
      ]

      result = service.send(:redis_keys)
      expect(result).to eq(expected_keys)
    end
  end

  describe '#fetch_members_to_remove' do
    it 'returns only members that belong to the account' do
      members = ['1:2:1', '1:2:2']
      allow(redis_util).to receive(:fetch_members).with('some_key').and_return(members)

      result = service.send(:fetch_members_to_remove, 'some_key')
      expect(result).to match_array(['1:2:1', '1:2:2'])
    end

    it 'returns empty array if no members belong to the account' do
      members = ['2:2:1', '2:2:2']
      allow(redis_util).to receive(:fetch_members).with('some_key').and_return(members)

      result = service.send(:fetch_members_to_remove, 'some_key')
      expect(result).to eq([])
    end
  end
end
