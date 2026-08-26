# frozen_string_literal: true
require "#{ROOT}/app/services/workschedule/reassign_to_default_calendar"
RSpec.describe Workschedule::ReassignToDefaultCalendar, type: :unit do

  let(:business_calendar_id) { 1 }
  let(:default_calendar) { instance_double('BusinessCalendar', id: 1) }
  let(:work_schedules) { instance_double('ActiveRecord::Relation') }
  let(:account) { instance_double('Account', default_business_calendar: default_calendar, work_schedules: work_schedules) }
  let(:work_schedule_ids_to_reassign) { [1, 2, 3] }
  let(:agents_availability_updater) { instance_double('BusinessHour::AgentsAvailabilityUpdater', call: true) }

  subject(:service) { described_class.new(business_calendar_id: business_calendar_id ) }

  before do
    allow(service).to receive(:current_account).and_return(account)
    stub_const('BusinessHour::AgentsAvailabilityUpdater', class_double('BusinessHour::AgentsAvailabilityUpdater').as_stubbed_const)
    allow(BusinessHour::AgentsAvailabilityUpdater).to receive(:new).with(business_calendar_id: default_calendar.id).and_return(agents_availability_updater)
  end

  describe '#initialize' do
    it 'initializes with all arguments provided' do
      expect(service.business_calendar_id).to eq(business_calendar_id)
    end
  end

  describe '#call' do
    before do
      allow(account).to receive(:work_schedules).and_return(work_schedules)
      allow(work_schedules).to receive(:update_all_in_batches)
      allow(account).to receive(:itsm_agent_availability?).and_return(true)
      allow(account).to receive_message_chain(:work_schedules, :where, :ids).and_return(work_schedule_ids_to_reassign)
    end

    it 'calls reassign work_schedules to default_calendar and update agents availability' do
      service.call
      expect(work_schedules).to have_received(:update_all_in_batches).with(
        { business_calendar_id: account.default_business_calendar.id },
        { id: work_schedule_ids_to_reassign },
        { exec_method_name: { sync_associated_agents_to_central: nil } }
      )
    end

    it 'sync agents availability with the default calendar when itsm_agent_availability is enabled' do
      expect(agents_availability_updater).to receive(:call)
      service.call
    end

    it 'should not sync agents availability with the default calendar when itsm_agent_availability is enabled' do
      allow(account).to receive(:itsm_agent_availability?).and_return(false)
      expect(agents_availability_updater).not_to receive(:call)
      service.call
    end
  end
end
