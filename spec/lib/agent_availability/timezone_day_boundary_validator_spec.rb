# frozen_string_literal: true
require 'spec_helper'
RSpec.describe AgentAvailability::TimezoneDayBoundaryValidator do
  describe '.near_start_or_end_of_day?' do
    subject(:result) { described_class.near_start_or_end_of_day?(time) }

    context 'when time is not a Time object' do
      let(:time) { '2024-01-01T00:00:00Z' }

      it 'raises an ArgumentError' do
        expect { result }.to raise_error(ArgumentError, 'Time must be a valid Time object')
      end
    end

    context 'when time is near the start of day in any timezone' do
      let(:time) { Time.utc(2024, 1, 1, 0, 10) }

      it 'returns true' do
        expect(result).to be true
      end
    end

    context 'when time is near the end of day in any timezone' do
      let(:time) { Time.utc(2024, 1, 1, 23, 50) }

      it 'returns true' do
        expect(result).to be true
      end
    end

    context 'when time is not near start or end of day in any timezone' do
      let(:time) { Time.utc(2024, 1, 1, 10, 30) }

      it 'returns false' do
        expect(result).to be false
      end
    end
  end
end
