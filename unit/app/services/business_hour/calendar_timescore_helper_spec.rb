# frozen_string_literal: true

# Helper uses days.blank? (ActiveSupport); unit run has no Rails — provide minimal blank?
class Array
  def blank?
    empty?
  end
end
class NilClass
  def blank?
    true
  end
end

require "#{ROOT}/app/services/business_hour/calendar_timescore_helper"

RSpec.describe BusinessHour::CalendarTimescoreHelper, type: :unit do
  describe '.build_days_and_type' do
    context 'when calendar is fullweek (holiday mode)' do
      let(:holiday_data) { [['Jan 26', 'Republic Day'], ['Aug 15', 'Independence Day']] }
      let(:calendar) do
        instance_double('BusinessCalendar',
          fullweek: true,
          holiday_data: holiday_data,
          weekdays: [1, 2, 3, 4, 5])
      end

      it 'returns holiday dates and :holiday type' do
        days, day_type = described_class.build_days_and_type(calendar)

        expect(days).to eq(['Jan 26', 'Aug 15'])
        expect(day_type).to eq(:holiday)
      end
    end

    context 'when calendar is weekday mode' do
      let(:weekdays) { [1, 2, 3, 4, 5] }
      let(:calendar) do
        instance_double('BusinessCalendar',
          fullweek: false,
          holiday_data: [['Jan 26', 'Republic Day']],
          weekdays: weekdays)
      end

      it 'returns weekdays and :workday type' do
        days, day_type = described_class.build_days_and_type(calendar)

        expect(days).to eq([1, 2, 3, 4, 5])
        expect(day_type).to eq(:workday)
      end
    end
  end

  describe '.process_calendar' do
    context 'when calendar has non-blank days' do
      let(:calendar) do
        instance_double('BusinessCalendar',
          fullweek: true,
          holiday_data: [['Jan 26', 'Republic Day']],
          weekdays: nil)
      end

      it 'yields calendar, days, and day_type to the block' do
        received = nil
        described_class.process_calendar(calendar) do |cal, days, day_type|
          received = [cal, days, day_type]
        end

        expect(received).not_to be_nil
        expect(received[0]).to eq(calendar)
        expect(received[1]).to eq(['Jan 26'])
        expect(received[2]).to eq(:holiday)
      end

      it 'invokes the block exactly once' do
        call_count = 0
        described_class.process_calendar(calendar) { |*_| call_count += 1 }

        expect(call_count).to eq(1)
      end
    end

    context 'when calendar has blank days (fullweek with no holidays)' do
      let(:calendar) do
        instance_double('BusinessCalendar',
          fullweek: true,
          holiday_data: [],
          weekdays: nil)
      end

      it 'does not yield to the block' do
        call_count = 0
        described_class.process_calendar(calendar) { |*_| call_count += 1 }

        expect(call_count).to eq(0)
      end
    end

    context 'when calendar has blank days (weekday mode with no weekdays)' do
      let(:calendar) do
        instance_double('BusinessCalendar',
          fullweek: false,
          holiday_data: [],
          weekdays: [])
      end

      it 'does not yield to the block' do
        call_count = 0
        described_class.process_calendar(calendar) { |*_| call_count += 1 }

        expect(call_count).to eq(0)
      end
    end
  end
end
