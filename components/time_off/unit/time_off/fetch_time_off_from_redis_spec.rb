# frozen_string_literal: true
require_relative '../../lib/time_off/services/fetch_time_off_from_redis.rb'
require_relative 'mock_active_record_methods'

RSpec.describe TimeOff::Services::FetchTimeOffFromRedis, type: :unit do
  describe '#call' do
    let(:account_id) { 1 }
    let(:time) { Time.now.getlocal }
    let(:start_key) { 'mock_start_key' }
    let(:end_key) { 'mock_end_key' }
    let(:start_data) { %w[time_off_1 time_off_2] }
    let(:end_data) { %w[time_off_3 time_off_4] }
    let(:mock_redis_keys) do
      double('RedisKeys',
        time_off_start: start_key,
        time_off_end: end_key
      )
    end

    before do
      stub_const('BaseRedis', Class.new do
        def self.zrangebyscore(_key, _start, _stop)
        end
      end)

      allow(BaseRedis).to receive(:zrangebyscore).with(start_key, anything, anything).and_return(start_data)
      allow(BaseRedis).to receive(:zrangebyscore).with(end_key, anything, anything).and_return(end_data)
    end

    it 'returns an array with results from Redis queries' do
      result = described_class.new(account_id: account_id, time: time, redis_keys: mock_redis_keys).call
      expect(result).to eq([start_data, end_data])
    end
  end
end
