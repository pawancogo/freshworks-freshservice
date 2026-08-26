# frozen_string_literal: true
require "#{ROOT}/app/services/workschedule/calendar_timescore_updater"
RSpec.describe Workschedule::CalendarTimescoreUpdater, type: :unit do
  let(:work_schedule) { instance_double('WorkSchedule', destroyed?: false, saved_change_to_business_calendar_id: nil, business_calendar: current_calendar) }
  let(:current_calendar) { instance_double('BusinessCalendar', id: 1, fullweek: false, holiday_data: [['Jan 26', 'Republic Day'], ['August 15', 'Independence Day']], weekdays: [1, 2, 3, 4, 5]) }
  let(:prev_calendar) { instance_double('BusinessCalendar', id: 2, fullweek: true, holiday_data: [['Jan 26', 'Republic Day'], ['August 15', 'Independence Day']], weekdays: [1, 2, 3, 4, 5]) }
  let(:timescore_updater_class) { class_double('BusinessHour::TimeScore::Updater').as_stubbed_const }
  let(:timescore_updater_instance) { instance_double('BusinessHour::TimeScore::Updater', call: true) }
  let(:current_account) { instance_double('Account', id: 1) }
  let(:action) { :update }

  subject(:service) { described_class.new(work_schedule: work_schedule, action: action, timescore_updater_class: timescore_updater_class) }

  before do
    stub_const('Rails', Class.new)
    allow(Rails).to receive(:logger).and_return(double('Logger', tagged: nil, error: nil))
    allow(timescore_updater_class).to receive(:new).and_return(timescore_updater_instance)
    allow(service).to receive(:current_account).and_return(current_account)
  end

  describe '#call' do
    context 'when business_calendar is updated' do
      before do
        allow(work_schedule).to receive(:saved_change_to_business_calendar_id?).and_return(true)
        allow(work_schedule).to receive(:saved_change_to_business_calendar_id).and_return([2, 1])
        allow(service).to receive(:prev_calendar).and_return(prev_calendar)
      end

      it 'removes previous calendar timescores and updates current calendar timescores' do
        expect(service).to receive(:remove_calendar_timescores).with(prev_calendar)
        expect(service).to receive(:update_calendar_timescores).with(current_calendar)
        service.call
      end
    end

    context 'when work_schedule is destroyed' do
      let(:action) { :destroy }

      before do
        allow(work_schedule).to receive(:destroyed?).and_return(true)
      end

      it 'removes current calendar timescores' do
        expect(service).to receive(:remove_calendar_timescores).with(current_calendar)
        service.call
      end
    end

    context 'when workschedule is created' do
      let(:action) { :create }
      before do
        allow(work_schedule).to receive(:saved_change_to_business_calendar_id?).and_return(true)
        allow(work_schedule).to receive(:saved_change_to_business_calendar_id).and_return([nil, 1])
      end

      it 'removes previous calendar timescores and updates current calendar timescores' do
        expect(service).to receive(:update_calendar_timescores).with(current_calendar)
        service.call
      end
    end

    context 'when invalid action' do
      let(:action) { :soft_deleted }

      it 'removes previous calendar timescores and updates current calendar timescores' do
        expect(service).not_to receive(:update_calendar_timescores).with(current_calendar)
        service.call
      end
    end

    context 'when an error occurs' do
      before do
        allow(Rails.logger).to receive(:error)
        allow(service).to receive(:update_or_remove_calendar_timescores).and_raise(StandardError.new('Something went wrong'))
      end

      it 'logs the error' do
        expect(Rails.logger).to receive(:tagged).with("BusinessCalendarTimescoreUpdate - #{current_account.id}").and_yield
        expect(Rails.logger).to receive(:error).with(/Error while updating day timescores for workschedule business calendar -  Something went wrong/)
        service.call
      end
    end
  end

  describe '#update_calendar_timescores' do
    context 'when the calendar does not have multiple workschedules' do
      before do
        allow(service).to receive(:calendar_has_multiple_workschedules?).and_return(false)
      end

      context 'calls the timescore updater with update action' do
        it 'when calendar is not fullweek' do
          expect(timescore_updater_class).to receive(:new).with(
            business_calendar: current_calendar,
            day_type: :workday,
            action: :update,
            days: current_calendar.weekdays
          ).and_return(timescore_updater_instance)
          expect(timescore_updater_instance).to receive(:call)

          service.send(:update_calendar_timescores, current_calendar)
        end

        it 'when calendar is fullweek' do
          allow(current_calendar).to receive(:fullweek).and_return(true)
          expect(timescore_updater_class).to receive(:new).with(
            business_calendar: current_calendar,
            day_type: :holiday,
            action: :update,
            days: current_calendar.holiday_data.map(&:first)
          ).and_return(timescore_updater_instance)
          expect(timescore_updater_instance).to receive(:call)

          service.send(:update_calendar_timescores, current_calendar)
        end
      end
    end

    context 'when the calendar has multiple workschedules' do
      before do
        allow(service).to receive(:calendar_has_multiple_workschedules?).and_return(true)
      end

      it 'does not update calendar timescores' do
        expect(timescore_updater_class).not_to receive(:new)
        service.send(:update_calendar_timescores, current_calendar)
      end
    end
  end

  describe '#remove_calendar_timescores' do
    context 'when the calendar does not have multiple workschedules' do
      before do
        allow(service).to receive(:calendar_has_multiple_workschedules?).and_return(false)
      end

      context 'calls the timescore updater with remove action' do
        it 'when calendar is not fullweek' do
          expect(timescore_updater_class).to receive(:new).with(
            business_calendar: current_calendar,
            day_type: :workday,
            action: :remove,
            days: current_calendar.weekdays
          ).and_return(timescore_updater_instance)
          expect(timescore_updater_instance).to receive(:call)

          service.send(:remove_calendar_timescores, current_calendar)
        end

        it 'when calendar is fullweek' do
          allow(current_calendar).to receive(:fullweek).and_return(true)
          expect(timescore_updater_class).to receive(:new).with(
            business_calendar: current_calendar,
            day_type: :holiday,
            action: :remove,
            days: current_calendar.holiday_data.map(&:first)
          ).and_return(timescore_updater_instance)
          expect(timescore_updater_instance).to receive(:call)

          service.send(:remove_calendar_timescores, current_calendar)
        end
      end
    end

    context 'when the calendar has multiple workschedules' do
      before do
        allow(service).to receive(:calendar_has_multiple_workschedules?).and_return(true)
      end

      it 'does not remove calendar timescores' do
        expect(timescore_updater_class).not_to receive(:new)
        service.send(:remove_calendar_timescores, current_calendar)
      end
    end
  end

  describe '#prev_calendar' do
    context 'when there is a previous calendar' do
      before do
        allow(work_schedule).to receive(:saved_change_to_business_calendar_id).and_return([2, 1])
        allow(current_account).to receive_message_chain(:business_calendar, :find_by).with(id: 2).and_return(prev_calendar)
      end

      it 'returns the previous calendar' do
        expect(service.send(:prev_calendar)).to eq(prev_calendar)
      end

      it 'returns memoized previous calendar value without loading db' do
        subject.instance_variable_set(:@_prev_calendar, prev_calendar)
        expect(current_account.business_calendar).not_to receive(:find_by)
        expect(subject.send(:prev_calendar)).to eq(prev_calendar)
      end
    end

    context 'when there is no previous calendar' do
      before do
        allow(work_schedule).to receive(:saved_change_to_business_calendar_id).and_return(nil)
      end

      it 'returns nil' do
        expect(service.send(:prev_calendar)).to be_nil
      end
    end
  end
end
