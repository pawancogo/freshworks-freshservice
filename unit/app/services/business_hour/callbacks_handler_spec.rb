# frozen_string_literal: true
require "#{ROOT}/app/services/business_hour/callbacks_handler"
RSpec.describe BusinessHour::CallbacksHandler, type: :unit do
  let(:business_calendar) { instance_double('BusinessCalendar', id: 123) }
  let(:action) { :update }
  let(:current_account) { instance_double('Account', itsm_agent_availability?: true, id: 1) }
  let(:handler) { described_class.new(business_calendar: business_calendar, action: action) }
  let(:work_schedules) { double('WorkScheduleAssociation') }

  before do
    allow(business_calendar).to receive(:work_schedules).and_return(work_schedules)
    allow(work_schedules).to receive(:exists?).and_return(true)
    allow(handler).to receive(:current_account).and_return(current_account)

    stub_const('SidekiqWorker', class_double('SidekiqWorker').as_stubbed_const)
    stub_const('UpdateAgentsAvailability', Class.new)
    stub_const('ReassignWorkSchedulesToDefaultCalendar', Class.new)
    stub_const('TaggedLogWriter', Class.new)

    allow(SidekiqWorker).to receive(:enqueue)
    allow(TaggedLogWriter).to receive(:error)
    allow(BusinessHour::SyncCalendarDayTimescore).to receive(:new).with(business_calendar: business_calendar).and_return(double(call: true))
  end

  describe '#execute' do
    context 'when action is :update' do
      it 'calls update_agents_availability and sync_day_timescores when business_hour config is updated' do
        allow(handler).to receive(:business_hour_configs_updated?).and_return(true)
        handler.execute
        expect(SidekiqWorker).to have_received(:enqueue).with(UpdateAgentsAvailability, business_calendar_id: business_calendar.id)
        expect(BusinessHour::SyncCalendarDayTimescore).to have_received(:new).with(business_calendar: business_calendar)
      end

      it 'does not perform any actions when business_hour config is not updated' do
        allow(handler).to receive(:business_hour_configs_updated?).and_return(false)
        handler.execute
        expect(SidekiqWorker).not_to have_received(:enqueue)
        expect(BusinessHour::SyncCalendarDayTimescore).not_to have_received(:new)
      end

      it 'does not perform any actions when work_schedules are not associated' do
        allow(business_calendar).to receive(:work_schedules).and_return(nil)
        handler.execute
        expect(SidekiqWorker).not_to have_received(:enqueue)
        expect(BusinessHour::SyncCalendarDayTimescore).not_to have_received(:new)
      end
    end

    context 'when action is :destroy' do
      let(:action) { :destroy }

      it 'calls reassign_work_schedules and sync_day_timescores when work_schedules are associated' do
        allow(handler).to receive(:work_schedules_associated?).and_return(true)
        handler.execute
        expect(SidekiqWorker).to have_received(:enqueue).with(ReassignWorkSchedulesToDefaultCalendar, business_calendar_id: business_calendar.id)
        expect(BusinessHour::SyncCalendarDayTimescore).to have_received(:new).with(business_calendar: business_calendar)
      end

      it 'does not perform any actions when work_schedules are not associated' do
        allow(business_calendar).to receive(:work_schedules).and_return(nil)
        handler.execute
        expect(SidekiqWorker).not_to have_received(:enqueue)
        expect(BusinessHour::SyncCalendarDayTimescore).not_to have_received(:new)
      end
    end

    context 'when an exception is raised' do
      it 'logs the error' do
        allow(work_schedules).to receive(:exists?).and_raise(StandardError.new('Something went wrong'))
        expect(TaggedLogWriter).to receive(:error) do |args|
          expect(args[:msg]).to match(/Error while executing update callbacks for business_calendar 123/)
          expect(args[:tag]).to eq("BusinessCalendarCallbacks - #{current_account.id}")
        end

        handler.execute
      end
    end
  end

  describe '#business_hour_configs_updated?' do
    it 'returns true when work schedules exist and any business data changed' do
      allow(handler).to receive(:work_schedules_associated?).and_return(true)
      allow(business_calendar).to receive(:saved_change_to_business_time_data?).and_return(true)
      expect(handler.send(:business_hour_configs_updated?)).to be true
    end

    it 'returns false when no work schedules' do
      allow(handler).to receive(:work_schedules_associated?).and_return(false)
      expect(handler.send(:business_hour_configs_updated?)).to be false
    end
  end

  describe '#update_agents_availability_based_on_config' do
    it 'enqueues job if itsm_agent_availability? is true' do
      expect(SidekiqWorker).to receive(:enqueue).with(UpdateAgentsAvailability, { business_calendar_id: business_calendar.id })
      handler.send(:update_agents_availability_based_on_config)
    end

    it 'does not enqueue job if itsm_agent_availability? is false' do
      allow(current_account).to receive(:itsm_agent_availability?).and_return(false)
      expect(SidekiqWorker).not_to receive(:enqueue)
      handler.send(:update_agents_availability_based_on_config)
    end
  end
end
