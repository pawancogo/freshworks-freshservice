# frozen_string_literal: true
require "#{ROOT}/app/services/business_hour/removed_days_finder"
RSpec.describe BusinessHour::RemovedDaysFinder, type: :unit do
  let(:business_calendar) do instance_double('BusinessCalendar', id: 123, fullweek: false,
    holiday_data: [['Jan 26', 'Republic Day'], ['August 15', 'Independence Day']], weekdays: [1, 2, 3, 4, 5], previous_changes: {}) end
  let(:removed_days_finder) { described_class.new(business_calendar: business_calendar) }

  describe '#call' do
    context 'when day_type is :workday' do
      before do
        allow(business_calendar).to receive(:fullweek).and_return(false)
        allow(business_calendar).to receive(:weekdays).and_return([1, 2, 3])
        allow(business_calendar).to receive(:previous_changes).and_return({
          'business_time_data' => [{'weekdays' => [1, 2, 3, 4, 5]}, {'weekdays' => [1, 2, 3]}]
        })
      end

      it 'returns removed weekdays' do
        expect(removed_days_finder.call).to eq([4, 5])
      end
    end

    context 'when day_type is :holiday' do
      before do
        allow(business_calendar).to receive(:fullweek).and_return(true)
        allow(business_calendar).to receive(:holiday_data).and_return([['Jan 26', 'Republic Day']])
        allow(business_calendar).to receive(:previous_changes).and_return({
          'holiday_data' => [[['Jan 26', 'Republic Day'], ['August 15', 'Independence Day']], [['Jan 26', 'Republic Day']]]
        })
      end

      it 'returns removed holidays' do
        expect(removed_days_finder.call).to eq(['August 15'])
      end
    end
  end

  describe 'day_type' do
    it 'returns :workday when fullweek is false' do
      allow(business_calendar).to receive(:fullweek).and_return(false)
      expect(removed_days_finder.send(:day_type)).to eq(:workday)
    end

    it 'returns :holiday when fullweek is true' do
      allow(business_calendar).to receive(:fullweek).and_return(true)
      expect(removed_days_finder.send(:day_type)).to eq(:holiday)
    end
  end
end
