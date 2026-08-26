# frozen_string_literal: true
require_relative '../../lib/time_off/services/remove_from_redis.rb'

RSpec.describe TimeOff::Services::RemoveFromRedis, type: :unit do
  describe '#call' do
    let(:account_id) { 1 }
    let(:time_off) { double('TimeOff', user_id: 42, id: 123) }
    let(:start_key) { 'mock_start_key' }
    let(:end_key) { 'mock_end_key' }
    let(:mock_redis_keys) do
      double('RedisKeys',
        time_off_start: start_key,
        time_off_end: end_key
      )
    end
    let(:service) { described_class.new(time_off: time_off, account_id: account_id, redis_keys: mock_redis_keys) }

    before do
      stub_const('BaseRedis', Class.new do
        def self.remove_others_sorted_key(_key, _value)
        end
      end)
      allow(BaseRedis).to receive(:remove_others_sorted_key)
    end

    it 'removes the time_off from the start key in Redis' do
      service.call
      expect(BaseRedis).to have_received(:remove_others_sorted_key).with(start_key, "#{time_off.user_id}:#{time_off.id}")
    end

    it 'removes the time_off from the end key in Redis' do
      service.call
      expect(BaseRedis).to have_received(:remove_others_sorted_key).with(end_key, "#{time_off.user_id}:#{time_off.id}")
    end
  end
end
