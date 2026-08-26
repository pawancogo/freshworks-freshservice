# frozen_string_literal: true
require "#{ROOT}/app/services/workschedule/callbacks_handler"
RSpec.describe Workschedule::CallbacksHandler, type: :unit do
  let(:work_schedule) { instance_double('WorkSchedule', id: 1, business_calendar_id: 42, destroyed?: false, saved_change_to_business_calendar_id?: false, destroyed?: false, removed_members: nil, added_members: nil) }
  let(:default_calendar) { instance_double('BusinessCalendar', id: 1) }
  let(:current_account) { instance_double('Account', id: 100, itsm_agent_availability?: true, default_business_calendar: default_calendar) }
  let(:timescore_updater_class) { class_double('CalendarTimescoreUpdater') }
  let(:timescore_updater_instance) { instance_double('CalendarTimescoreUpdater', call: true) }
  let(:agent_central_sync_class) { class_double('SyncAgentsToCentral') }
  let(:agent_central_sync_instance) { instance_double('SyncAgentsToCentral', call: true) }
  let(:action) { :update }

  subject(:handler) { described_class.new(work_schedule: work_schedule, action: action, timescore_updater_class: timescore_updater_class, agent_central_sync_class: agent_central_sync_class) }

  before do
    stub_const('Rails', Module.new)
    stub_const('SidekiqWorker', class_double('SidekiqWorker').as_stubbed_const)
    stub_const('BusinessHour::UpdateAgentsAvailability', class_double('BusinessHour::UpdateAgentsAvailability').as_stubbed_const)
    allow(handler).to receive(:current_account).and_return(current_account)
    allow(Rails).to receive(:logger).and_return(double('Logger', tagged: nil, error: nil))
    allow(timescore_updater_class).to receive(:new).and_return(timescore_updater_instance)
    allow(agent_central_sync_class).to receive(:new).and_return(agent_central_sync_instance)
  end

  describe '#execute' do
    it 'calls all callback methods' do
      expect(handler).to receive(:sync_calendar_timescores)
      expect(handler).to receive(:sync_agents_to_central)
      expect(handler).to receive(:update_agents_availability)

      handler.execute
    end

    it 'logs the error when an exception is raised' do
      allow(handler).to receive(:sync_calendar_timescores).and_raise(StandardError.new('Something went wrong'))
      expect(Rails.logger).to receive(:tagged).with("WorkscheduleCallbacks - #{current_account.id}").and_yield
      expect(Rails.logger).to receive(:error).with(/Error while executing callbacks for work_schedule 1 -  Something went wrong/)
      handler.execute
    end
  end

  describe '#sync_calendar_timescores' do
    it 'calls the timescore updater with the correct arguments' do
      expect(timescore_updater_class).to receive(:new).with(work_schedule: work_schedule, action: action).and_return(timescore_updater_instance)
      expect(timescore_updater_instance).to receive(:call)

      handler.send(:sync_calendar_timescores)
    end
  end

  describe '#sync_agents_to_central' do
    it 'sync agents to central when business_calendar is changed' do
      allow(work_schedule).to receive(:saved_change_to_business_calendar_id?).and_return(true)
      expect(agent_central_sync_class).to receive(:new).with(work_schedule: work_schedule).and_return(agent_central_sync_instance)
      expect(agent_central_sync_instance).to receive(:call)
      handler.send(:sync_agents_to_central)
    end

    it 'should not sync agents to central when business_calendar is not changed' do
      allow(work_schedule).to receive(:saved_change_to_business_calendar_id?).and_return(false)
      expect(agent_central_sync_class).not_to receive(:new)
      handler.send(:sync_agents_to_central)
    end
  end

  describe '#update_agents_availability' do
    context 'enqueue agent availability update based on current business_calendar' do
      it 'when business_calendar is updated' do
        allow(work_schedule).to receive(:saved_change_to_business_calendar_id?).and_return(true)
        expect(SidekiqWorker).to receive(:enqueue).with(::BusinessHour::UpdateAgentsAvailability, { business_calendar_id: 42 })

        handler.send(:update_agents_availability)
      end

      it 'when members are added to workschedule' do
        allow(work_schedule).to receive(:added_members).and_return([1])
        expect(SidekiqWorker).to receive(:enqueue).with(::BusinessHour::UpdateAgentsAvailability, { business_calendar_id: 42 })

        handler.send(:update_agents_availability)
      end
    end

    context 'enqueue agent availability update based on default business calendar' do
      it 'when members are removed from workschedule' do
        allow(work_schedule).to receive(:removed_members).and_return([2])
        expect(SidekiqWorker).to receive(:enqueue).with(::BusinessHour::UpdateAgentsAvailability, { business_calendar_id: default_calendar.id })

        handler.send(:update_agents_availability)
      end

      it 'when workschedule is destroyed' do
        allow(work_schedule).to receive(:destroyed?).and_return(true)
        expect(SidekiqWorker).to receive(:enqueue).with(::BusinessHour::UpdateAgentsAvailability, { business_calendar_id: default_calendar.id })

        handler.send(:update_agents_availability)
      end
    end

    context 'when itsm_agent_availability is disabled' do
      it 'should not enqueue agent availability update' do
        allow(current_account).to receive(:itsm_agent_availability?).and_return(false)
        expect(SidekiqWorker).not_to receive(:enqueue)

        handler.send(:update_agents_availability)
      end
    end
  end
end
