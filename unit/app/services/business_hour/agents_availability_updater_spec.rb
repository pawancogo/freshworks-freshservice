# frozen_string_literal: true
require "#{ROOT}/app/services/business_hour/agents_availability_updater"
RSpec.describe BusinessHour::AgentsAvailabilityUpdater, type: :unit do

  let(:business_calendar_id) { 1 }
  let(:within_hours) { true }
  let(:workhour_validator) { instance_double('WorkingHoursValidator', valid?: within_hours) }
  let(:current_account) { instance_double('Account') }
  let(:agents) { instance_double('Agent::Relation') }
  let(:current_time) { Time.new(2025, 12, 25, 9, 0, 0, '+05:30') }
  let(:work_schedule_ids) { [1, 2] }
  let(:user_ids_to_update) { [1, 2, 3] }
  let(:associated_user_ids) { [1, 2, 3, 4, 5] }
  let(:time_off_user_ids) { [4, 5] }
  let(:time_off_finder_class) { instance_double('TimeOff::Services::TimeOffAgentsFinder', call: time_off_user_ids) }

  subject(:service) { described_class.new(business_calendar_id: business_calendar_id , availability_validator_class: workhour_validator, time_off_finder_class: time_off_finder_class) }

  before do
    stub_const('Agent::AVAILABILITY_UPDATE_MODES', { manual: 1, scheduled: 2 })
    allow(service).to receive(:current_account).and_return(current_account)
    allow(current_account).to receive(:agents).and_return(agents)
    allow(Time).to receive(:zone).and_return(double('TimeZone', now: current_time))
    allow(current_account).to receive_message_chain(:work_schedules, :where, :ids).and_return(work_schedule_ids)
    allow(current_account).to receive_message_chain(:associated_users, :active_non_system_and_guest_users, :where, :ids).and_return(associated_user_ids)
  end

  describe '#initialize' do
    it 'initializes with all arguments provided' do
      expect(service.business_calendar_id).to eq(business_calendar_id)
      expect(service.availability_validator_class).to eq(workhour_validator)
    end
  end

  describe '#call' do
    it 'calls update_agent_availability' do
      expect(service).to receive(:update_availability)
      service.call
    end
  end

  describe '#update_agent_availability' do

    before do
      allow(service).to receive(:time_off_user_ids).and_return(time_off_user_ids)
      allow(workhour_validator).to receive(:new).with(business_calendar_id: business_calendar_id).and_return(workhour_validator)
      allow(agents).to receive(:update_all_in_batches)
    end

    context 'when current time is within business hours' do
      it 'updates agents availability to true' do
        service.call
        expect(agents).to have_received(:update_all_in_batches).with(
            { available: true, updated_at: current_time, active_since: current_time },
            ['user_id IN (?) AND available != ? AND availability_mode = ?', user_ids_to_update, true, 2],
            { exec_method_name: { update_round_robin_cache: nil, push_to_central_v2: nil } }
        )
      end
    end

    context 'when current time is outside business hours' do
      let(:within_hours) { false }

      it 'updates agents availability to false' do
        service.call
        expect(agents).to have_received(:update_all_in_batches).with(
            { available: false, updated_at: current_time, active_since: current_time },
            ['user_id IN (?) AND available != ? AND availability_mode = ?', user_ids_to_update, false, 2],
            { exec_method_name: { update_round_robin_cache: nil, push_to_central_v2: nil } }
        )
      end
    end
  end

  describe '#time_off_user_ids' do
    it 'returns time off user ids' do
      expect(service.send(:time_off_user_ids)).to eq(time_off_user_ids)
    end

    it 'returns empty array' do
      allow(time_off_finder_class).to receive(:call).and_return([])
      expect(service.send(:time_off_user_ids)).to eq([])
    end
  end

  describe '#user_ids_to_update' do
    it 'returns user ids to update when time off users is empty' do
      allow(service).to receive(:associated_user_ids).and_return(associated_user_ids)
      allow(service).to receive(:time_off_user_ids).and_return([])
      expect(service.send(:user_ids_to_update)).to eq(associated_user_ids)
    end

    it 'returns user ids excluding those on time off' do
      allow(service).to receive(:associated_user_ids).and_return(associated_user_ids)
      allow(service).to receive(:time_off_user_ids).and_return(time_off_user_ids)
      expect(service.send(:user_ids_to_update)).to eq(user_ids_to_update)
    end
  end
end
