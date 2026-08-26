# frozen_string_literal: true
require 'rails_helper'
RSpec.describe AgentAvailability::TimeScoreRangeCalculator do

  before do
    allow(Time).to receive(:zone).and_return(ActiveSupport::TimeZone['UTC'])
  end

  context '#calculate' do
    context 'with invalid time' do
      it 'raises an ArgumentError for non-Time input' do
        expect do
          described_class.calculate(time: 'invalid time', day_type: :workday)
        end.to raise_error(ArgumentError, 'Time must be a valid Time object')
      end
    end

    context 'for workday scoring' do
      let(:time) { Time.zone.parse('2025-05-06 10:17:00 UTC') }

      it 'returns weekly scores' do
        start_time = Time.zone.parse('2025-05-06 10:14:00 UTC')
        end_time   = Time.zone.parse('2025-05-06 10:28:00 UTC')

        expect(UtcTimeScoreCalculator).to receive(:weekly_score).with(start_time.strftime('%A %I:%M %p UTC%:z')).and_return(3494)
        expect(UtcTimeScoreCalculator).to receive(:weekly_score).with(end_time.strftime('%A %I:%M %p UTC%:z')).and_return(3508)

        scores = described_class.calculate(time: time, day_type: 'workday')
        expect(scores).to eq([3494, 3508])
      end
    end

    context 'for holiday scoring' do
      let(:time) { Time.zone.parse('2025-05-06 01:01:00 UTC') }

      it 'returns yearly scores' do
        start_time = Time.zone.parse('2025-05-06 00:59:00 UTC')
        end_time   = Time.zone.parse('2025-05-06 01:13:00 UTC')

        expect(UtcTimeScoreCalculator).to receive(:yearly_score).with(start_time.strftime('%b %d %I:%M %p UTC%:z')).and_return(517019)
        expect(UtcTimeScoreCalculator).to receive(:yearly_score).with(end_time.strftime('%b %d %I:%M %p UTC%:z')).and_return(517033)

        scores = described_class.calculate(time: time, day_type: 'holiday')
        expect(scores).to eq([517019, 517033])
      end
    end
  end

  context '#calculate_time_window' do
    it 'adjusts time window correctly for mid-block time' do
      time = Time.zone.parse('2025-05-06 10:17:00 UTC')

      scores = described_class.send(:calculate_time_window, time)

      expect(scores).to eq([
        Time.zone.parse('2025-05-06 10:14:00 UTC'),
        Time.zone.parse('2025-05-06 10:28:00 UTC')
      ])
    end

    it 'adjusts time window correctly near 15 block boundaries' do
      time = Time.zone.parse('2025-05-06 10:00:00 UTC')

      scores = described_class.send(:calculate_time_window, time)

      expect(scores).to eq([
        Time.zone.parse('2025-05-06 09:59:00 UTC'),
        Time.zone.parse('2025-05-06 10:13:00 UTC')
      ])
    end
  end
end
