# frozen_string_literal: true
require "#{ROOT}/app/services/business_hour/time_score/score_builder_factory"
RSpec.describe BusinessHour::TimeScore::ScoreBuilderFactory, type: :unit do
  let(:business_calendar) { instance_double('BusinessCalendar', weekdays: [1, 2, 3, 4, 5], holiday_data: [['Jan 26', 'Republic Day'], ['August 15', 'Independence Day']]) }
  let(:action) { :update }

  describe '#build' do
    context 'when day_type is :workday' do
      let(:day_type) { :workday }
      let(:days) { business_calendar.weekdays }

      it 'returns an instance of WorkdayScoreBuilder' do
        workday_builder = instance_double('WorkdayScoreBuilder')
        stub_const('WorkdayScoreBuilder', Class.new)
        allow(WorkdayScoreBuilder).to receive(:new).with(business_calendar: business_calendar, days: days, action: action).and_return(workday_builder)
        result = described_class.build(business_calendar, day_type, days, action)

        expect(result).to eq(workday_builder)
        expect(WorkdayScoreBuilder).to have_received(:new).with(
          business_calendar: business_calendar,
          days: days,
          action: action
        )
      end
    end

    context 'when day_type is :holiday' do
      let(:day_type) { :holiday }
      let(:days) { business_calendar.holiday_data.map(&:first) }

      it 'returns an instance of HolidayScoreBuilder' do
        holiday_builder = instance_double('HolidayScoreBuilder')
        stub_const('HolidayScoreBuilder', Class.new)
        allow(HolidayScoreBuilder).to receive(:new).with(business_calendar: business_calendar, days: days, action: action).and_return(holiday_builder)

        result = described_class.build(business_calendar, day_type, days, action)
        expect(result).to eq(holiday_builder)
        expect(HolidayScoreBuilder).to have_received(:new).with(
          business_calendar: business_calendar,
          days: days,
          action: action
        )
      end
    end

    context 'when day_type is unsupported' do
      let(:day_type) { :unsupported_type }

      it 'raises an ArgumentError' do
        expect do
          described_class.build(business_calendar, day_type, business_calendar.weekdays, action)
        end.to raise_error(ArgumentError, "Unsupported day_type: #{day_type}")
      end
    end
  end
end
