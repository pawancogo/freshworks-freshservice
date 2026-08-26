# frozen_string_literal: true
require_relative '../../lib/time_off/services/update_redis.rb'

class BaseRedis
  def self.set_others_sorted_key(*_args)
  end
end

RSpec.describe TimeOff::Services::UpdateRedis, type: :unit do
  let(:time_off) { double('TimeOff', start_date: Time.now.getlocal, end_date: Time.now.getlocal + 86400, user_id: 42, id: 1) }
  let(:account_id) { 123 }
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
    allow(BaseRedis).to receive(:set_others_sorted_key)
  end

  describe '#call' do
    it 'updates Redis with the correct start key' do
      service.call

      expect(BaseRedis).to have_received(:set_others_sorted_key).with(
        start_key,
        time_off.start_date.to_i,
        "#{time_off.user_id}:#{time_off.id}"
      )
    end

    it 'updates Redis with the correct end key' do
      service.call

      expect(BaseRedis).to have_received(:set_others_sorted_key).with(
        end_key,
        time_off.end_date.to_i,
        "#{time_off.user_id}:#{time_off.id}"
      )
    end
  end
end
