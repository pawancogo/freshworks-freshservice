# frozen_string_literal: true
require "#{ROOT}/app/services/business_hour/sync_calendar_day_timescore"
RSpec.describe BusinessHour::SyncCalendarDayTimescore, type: :unit do

  let(:business_calendar) do instance_double('BusinessCalendar', id: 123, fullweek: false, deleted?: false, destroyed?: false,
    holiday_data: [['Jan 26', 'Republic Day'], ['August 15', 'Independence Day']], weekdays: [1, 2, 3, 4, 5], previous_changes: {}) end
  let(:timescore_updater_class) { class_double('TimeScore::Updater') }
  let(:timescore_updater_class_instance) { instance_double('TimeScore::Updater', call: true) }
  let(:removed_weekdays) { [1, 2] }
  let(:removed_holidays) { ['Jan 26'] }
  let(:removed_days_finder) { instance_double('RemovedDaysFinder') }
  let(:weekdays) { business_calendar.weekdays }
  let(:holidays) { business_calendar.holiday_data.map(&:first) }

  subject(:service) { described_class.new(business_calendar: business_calendar, timescore_updater_class: timescore_updater_class) }

  before do
    allow(service).to receive(:current_account).and_return(instance_double('Account', id: 1))
    allow(timescore_updater_class).to receive(:new).and_return(timescore_updater_class_instance)
    stub_const('RemovedDaysFinder', class_double('RemovedDaysFinder').as_stubbed_const)
    allow(RemovedDaysFinder).to receive(:new).and_return(removed_days_finder)
    stub_const('TaggedLogWriter', Class.new)
    allow(TaggedLogWriter).to receive(:error)
  end

  describe '#initialize' do
    it 'initializes with all arguments provided' do
      expect(service.business_calendar).to eq(business_calendar)
      expect(service.timescore_updater_class).to eq(timescore_updater_class)
    end
  end

  describe '#call' do
    it 'calls update_or_remove_timescores' do
      expect(service).to receive(:update_or_remove_timescores)
      service.call
    end

    it 'logs the error when an exception occurs' do
      allow(service).to receive(:update_or_remove_timescores).and_raise(StandardError, 'Something went wrong')
      expect(TaggedLogWriter).to receive(:error) do |args|
        expect(args[:msg]).to match(/Error while updating day timescores for business calendar - 123/)
        expect(args[:tag]).to eq('BusinessCalendarTimescoreUpdate - 1')
      end

      service.call
    end
  end

  describe '#update_or_remove_timescores' do
    context 'when switched to fullweek' do
      it 'removes workday timescores and updates holiday timescores' do
        allow(service).to receive(:switched_to_fullweek?).and_return(true)
        expect(timescore_updater_class).to receive(:new).with(business_calendar: business_calendar, day_type: :workday, action: :remove, days: weekdays).and_return(timescore_updater_class_instance)
        expect(timescore_updater_class).to receive(:new).with(business_calendar: business_calendar, day_type: :holiday, action: :update, days: holidays).and_return(timescore_updater_class_instance)
        service.call
      end
    end

    context 'when switched to weekdays' do
      it 'removes holiday timescores and updates workday timescores' do
        allow(service).to receive(:switched_to_weekdays?).and_return(true)
        expect(timescore_updater_class).to receive(:new).with(business_calendar: business_calendar, day_type: :holiday, action: :remove, days: holidays).and_return(timescore_updater_class_instance)
        expect(timescore_updater_class).to receive(:new).with(business_calendar: business_calendar, day_type: :workday, action: :update, days: weekdays).and_return(timescore_updater_class_instance)
        service.call
      end
    end

    context 'when business calendar is deleted or destroyed' do
      it 'removes weekday timescores if calendar is not fullweek' do
        allow(service).to receive(:business_calendar_deleted?).and_return(true)
        expect(timescore_updater_class).to receive(:new).with(business_calendar: business_calendar, day_type: :workday, action: :remove, days: weekdays).and_return(timescore_updater_class_instance)
        service.call
      end

      it 'removes holiday timescores if calendar is fullweek' do
        allow(business_calendar).to receive(:fullweek).and_return(true)
        allow(service).to receive(:business_calendar_deleted?).and_return(true)
        expect(timescore_updater_class).to receive(:new).with(business_calendar: business_calendar, day_type: :holiday, action: :remove, days: holidays).and_return(timescore_updater_class_instance)
        service.call
      end
    end

    context 'when business_calendar configs are updated' do
      it 'updates and removes workday timescores for current config' do
        current_weekdays = weekdays - removed_weekdays
        allow(service).to receive(:weekdays).and_return(current_weekdays)
        allow(service).to receive(:removed_days).and_return(removed_weekdays)
        expect(timescore_updater_class).to receive(:new).with(business_calendar: business_calendar, day_type: :workday, action: :update, days: current_weekdays).and_return(timescore_updater_class_instance)
        expect(timescore_updater_class).to receive(:new).with(business_calendar: business_calendar, day_type: :workday, action: :remove, days: removed_weekdays).and_return(timescore_updater_class_instance)
        service.call
      end

      it 'updates and removes holiday timescores for current config when calendar is fullweek' do
        current_holidays = holidays - removed_holidays
        allow(business_calendar).to receive(:fullweek).and_return(true)
        allow(service).to receive(:holidays).and_return(current_holidays)
        allow(service).to receive(:removed_days).and_return(removed_holidays)
        expect(timescore_updater_class).to receive(:new).with(business_calendar: business_calendar, day_type: :holiday, action: :update, days: current_holidays).and_return(timescore_updater_class_instance)
        expect(timescore_updater_class).to receive(:new).with(business_calendar: business_calendar, day_type: :holiday, action: :remove, days: removed_holidays).and_return(timescore_updater_class_instance)
        service.call
      end
    end
  end
end
