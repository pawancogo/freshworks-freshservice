# frozen_string_literal: true

require_relative '../../lib/time_off/services/time_off_agents_finder.rb'

RSpec.describe TimeOff::Services::TimeOffAgentsFinder, type: :unit do
  let(:time) { Time.now.getlocal }
  let(:fetch_time_off_from_redis_class) { double('TimeOff::Services::FetchTimeOffFromRedis') }
  let(:service) { described_class.new(time: time, fetch_time_off_from_redis_class: fetch_time_off_from_redis_class) }
  let(:redis_data) { [%w[42:1 43:2], %w[42:1 44:3]] } # Mocked Redis data

  before do
    allow(fetch_time_off_from_redis_class).to receive(:call).with(time: time).and_return(redis_data)
  end

  describe '#call' do
    it 'queries Redis for time-offs' do
      service.call
      expect(fetch_time_off_from_redis_class).to have_received(:call).with(time: time)
    end

    it 'returns the correct user IDs based on the intersection of time-offs' do
      result = service.call
      expect(result).to eq([42]) # Only user ID 42 is in both arrays
    end

    context 'when there is no intersection' do
      let(:redis_data) { [%w[42:1], %w[43:2]] }

      it 'returns an empty array' do
        result = service.call
        expect(result).to eq([])
      end
    end

    context 'when Redis data is empty' do
      let(:redis_data) { [[], []] }

      it 'returns an empty array' do
        result = service.call
        expect(result).to eq([])
      end
    end
  end
end
