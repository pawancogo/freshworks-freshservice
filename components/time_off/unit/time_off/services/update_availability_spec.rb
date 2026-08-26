# frozen_string_literal: true
require_relative '../../../lib/time_off/services/update_availability.rb'

RSpec.describe TimeOff::Services::UpdateAvailability, type: :unit do
  let(:time_off_id) { 21 }
  let(:type) { 'start' }
  let(:version) { 1640995200 }
  let(:account_id) { 1 }
  let(:user_id) { 2 }
  let(:current_time) { Time.new(2025, 12, 25, 9, 0, 0, '+05:30') }

  subject(:service) { described_class.new(time_off_id: time_off_id, type: type, version: version) }

  before do
    stub_const('ApplicationService', Class.new)
    stub_const('Account', Class.new)
    stub_const('TimeOff::Request', Class.new)
    stub_const('User', Class.new)
    stub_const('Agent', Class.new)
    stub_const('BusinessCalendar', Class.new)
    stub_const('ActiveRecord::Relation', Class.new)
    stub_const('BusinessHour::WorkingHoursValidator', Class.new)
    stub_const('TimeOff::Services::RemoveFromRedis', Class.new)

    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:time_off_requests).and_return(time_off_requests_relation)
    allow(Time).to receive(:zone).and_return(double('TimeZone', now: current_time))

    allow(BusinessHour::WorkingHoursValidator).to receive(:new).and_return(working_hours_validator)

    allow(TimeOff::Services::RemoveFromRedis).to receive(:call)

    allow(agent).to receive(:available=)
    allow(agent).to receive(:active_since=)
    allow(agent).to receive(:save!)
  end

  let(:time_off) { double('TimeOff::Request', id: time_off_id, user: user, account_id: account_id, start_date: Time.at(version).getlocal, end_date: Time.at(version + 86400).getlocal) }
  let(:user) { double('User', id: user_id, agent: agent, business_calendar: business_calendar) }
  let(:agent) { double('Agent') }
  let(:business_calendar) { double('BusinessCalendar', id: 1) }
  let(:account) { double('Account') }
  let(:time_off_requests_relation) { double('ActiveRecord::Relation') }
  let(:working_hours_validator) { double('BusinessHour::WorkingHoursValidator', valid?: true) }

  describe '#initialize' do
    context 'when time_off exists' do
      before do
        allow(time_off_requests_relation).to receive(:find_by).with(id: time_off_id).and_return(time_off)
      end

      it 'loads time_off, user, and calendar successfully' do
        expect(service.time_off).to eq(time_off)
        expect(service.user).to eq(user)
        expect(service.calendar).to eq(business_calendar)
        expect(service.type).to eq(type)
        expect(service.version).to eq(version)
      end
    end

    context 'when time_off does not exist' do
      before do
        allow(time_off_requests_relation).to receive(:find_by).with(id: time_off_id).and_return(nil)
      end

      it 'sets time_off, user, and calendar to nil' do
        expect(service.time_off).to be_nil
        expect(service.user).to be_nil
        expect(service.calendar).to be_nil
      end
    end

    context 'when user has no business_calendar' do
      let(:user_without_calendar) { double('User', id: user_id, agent: agent, business_calendar: nil) }
      let(:time_off_without_calendar) { double('TimeOff::Request', id: time_off_id, user: user_without_calendar, account_id: account_id, start_date: Time.at(version).getlocal, end_date: Time.at(version + 86400).getlocal) }

      before do
        allow(time_off_requests_relation).to receive(:find_by).with(id: time_off_id).and_return(time_off_without_calendar)
      end

      it 'sets calendar to nil' do
        expect(service.calendar).to be_nil
      end
    end
  end

  describe '#call' do
    context 'when time_off is not found' do
      before do
        allow(time_off_requests_relation).to receive(:find_by).with(id: time_off_id).and_return(nil)
      end

      it 'returns early without processing' do
        expect(agent).not_to receive(:available=)
        expect(agent).not_to receive(:active_since=)
        expect(agent).not_to receive(:save!)
        service.call
      end
    end

    context 'when user is not found' do
      let(:time_off_without_user) { double('TimeOff::Request', id: time_off_id, user: nil, account_id: account_id, start_date: Time.at(version).getlocal, end_date: Time.at(version + 86400).getlocal) }

      before do
        allow(time_off_requests_relation).to receive(:find_by).with(id: time_off_id).and_return(time_off_without_user)
      end

      it 'returns early without processing' do
        expect(agent).not_to receive(:available=)
        expect(agent).not_to receive(:active_since=)
        expect(agent).not_to receive(:save!)
        service.call
      end
    end

    context 'when version does not match start_date' do
      let(:different_version) { version + 3600 } # Different timestamp

      before do
        allow(time_off_requests_relation).to receive(:find_by).with(id: time_off_id).and_return(time_off)
        allow(time_off).to receive(:start_date).and_return(Time.at(version).getlocal)
      end

      subject(:service) { described_class.new(time_off_id: time_off_id, type: 'start', version: different_version) }

      it 'returns early without processing' do
        expect(agent).not_to receive(:available=)
        expect(agent).not_to receive(:active_since=)
        expect(agent).not_to receive(:save!)
        service.call
      end
    end

    context 'when version does not match end_date' do
      let(:different_version) { version + 3600 } # Different timestamp

      before do
        allow(time_off_requests_relation).to receive(:find_by).with(id: time_off_id).and_return(time_off)
        allow(time_off).to receive(:end_date).and_return(Time.at(version).getlocal)
      end

      subject(:service) { described_class.new(time_off_id: time_off_id, type: 'end', version: different_version) }

      it 'returns early without processing' do
        expect(agent).not_to receive(:available=)
        expect(agent).not_to receive(:active_since=)
        expect(agent).not_to receive(:save!)
        service.call
      end
    end

    context 'when user has no agent' do
      let(:user_without_agent) { double('User', id: user_id, agent: nil, business_calendar: business_calendar) }
      let(:time_off_without_agent) { double('TimeOff::Request', id: time_off_id, user: user_without_agent, account_id: account_id, start_date: Time.at(version).getlocal, end_date: Time.at(version + 86400).getlocal) }

      before do
        allow(time_off_requests_relation).to receive(:find_by).with(id: time_off_id).and_return(time_off_without_agent)
      end

      it 'returns early without processing' do
        expect(agent).not_to receive(:available=)
        expect(agent).not_to receive(:active_since=)
        expect(agent).not_to receive(:save!)
        service.call
      end
    end

    context 'when all conditions are met' do
      before do
        allow(time_off_requests_relation).to receive(:find_by).with(id: time_off_id).and_return(time_off)
        allow(time_off).to receive(:start_date).and_return(Time.at(version).getlocal)
        allow(time_off).to receive(:end_date).and_return(Time.at(version).getlocal)
      end

      context 'when type is "start"' do
        it 'sets agent availability and calls save!' do
          expect(service).to receive(:set_agent_availability)
          expect(TimeOff::Services::RemoveFromRedis).not_to receive(:call)
          service.call
        end
      end

      context 'when type is "end"' do
        let(:type) { 'end' }

        it 'sets agent availability and removes redis keys' do
          expect(service).to receive(:set_agent_availability)
          expect(TimeOff::Services::RemoveFromRedis).to receive(:call).with(time_off: time_off, account_id: account_id)
          service.call
        end
      end
    end
  end

  describe '#set_agent_availability' do
    before do
      allow(time_off_requests_relation).to receive(:find_by).with(id: time_off_id).and_return(time_off)
    end

    context 'when type is "start"' do
      it 'sets agent availability to false' do
        expect(agent).to receive(:available=).with(false)
        expect(agent).to receive(:active_since=).with(current_time)
        expect(agent).to receive(:save!)
        service.set_agent_availability
      end
    end

    context 'when type is "end"' do
      let(:type) { 'end' }

      context 'when agent has manual availability update mode' do
        before do
          allow(agent).to receive(:manual_availability_update?).and_return(true)
          allow(agent).to receive(:schedule_based_availability_update?).and_return(false)
        end

        it 'sets agent availability to true regardless of work schedule' do
          expect(agent).to receive(:available=).with(true)
          expect(agent).to receive(:active_since=).with(current_time)
          expect(agent).to receive(:save!)
          service.set_agent_availability
        end
      end

      context 'when agent has schedule-based availability update mode' do
        before do
          allow(agent).to receive(:manual_availability_update?).and_return(false)
          allow(agent).to receive(:schedule_based_availability_update?).and_return(true)
        end

        context 'when user is in active work schedule' do
          before do
            allow(working_hours_validator).to receive(:valid?).and_return(true)
          end

          it 'sets agent availability to true' do
            expect(agent).to receive(:available=).with(true)
            expect(agent).to receive(:active_since=).with(current_time)
            expect(agent).to receive(:save!)
            service.set_agent_availability
          end
        end

        context 'when user is not in active work schedule' do
          before do
            allow(working_hours_validator).to receive(:valid?).and_return(false)
          end

          it 'sets agent availability to false' do
            expect(agent).to receive(:available=).with(false)
            expect(agent).to receive(:active_since=).with(current_time)
            expect(agent).to receive(:save!)
            service.set_agent_availability
          end
        end
      end
    end
  end

  describe '#user_in_active_work_schedule?' do
    before do
      allow(time_off_requests_relation).to receive(:find_by).with(id: time_off_id).and_return(time_off)
    end

    it 'creates BusinessHour::WorkingHoursValidator with correct calendar id' do
      expect(BusinessHour::WorkingHoursValidator).to receive(:new).with(business_calendar_id: business_calendar.id).and_return(working_hours_validator)
      expect(working_hours_validator).to receive(:valid?)
      service.send(:user_in_active_work_schedule?)
    end

    context 'when validator returns true' do
      before do
        allow(working_hours_validator).to receive(:valid?).and_return(true)
      end

      it 'returns true' do
        expect(service.send(:user_in_active_work_schedule?)).to be true
      end
    end

    context 'when validator returns false' do
      before do
        allow(working_hours_validator).to receive(:valid?).and_return(false)
      end

      it 'returns false' do
        expect(service.send(:user_in_active_work_schedule?)).to be false
      end
    end
  end

  describe '#load_data' do
    context 'when time_off exists' do
      before do
        allow(time_off_requests_relation).to receive(:find_by).with(id: time_off_id).and_return(time_off)
      end

      it 'returns time_off, user, and business_calendar' do
        result = service.send(:load_data, time_off_id)
        expect(result).to eq([time_off, user, business_calendar])
      end
    end

    context 'when time_off does not exist' do
      before do
        allow(time_off_requests_relation).to receive(:find_by).with(id: time_off_id).and_return(nil)
      end

      it 'returns array of nils' do
        result = service.send(:load_data, time_off_id)
        expect(result).to eq([nil, nil, nil])
      end
    end
  end

  describe '#remove_redis_keys' do
    before do
      allow(time_off_requests_relation).to receive(:find_by).with(id: time_off_id).and_return(time_off)
    end

    it 'calls TimeOff::Services::RemoveFromRedis with correct parameters' do
      expect(TimeOff::Services::RemoveFromRedis).to receive(:call).with(time_off: time_off, account_id: account_id)
      service.send(:remove_redis_keys)
    end
  end

  describe '#end_time_off?' do
    before do
      allow(time_off_requests_relation).to receive(:find_by).with(id: time_off_id).and_return(time_off)
    end

    context 'when agent has manual availability update mode' do
      before do
        allow(agent).to receive(:manual_availability_update?).and_return(true)
        allow(agent).to receive(:schedule_based_availability_update?).and_return(false)
      end

      it 'returns true regardless of work schedule' do
        expect(service.send(:end_time_off?, agent)).to be true
      end
    end

    context 'when agent has schedule-based availability update mode' do
      before do
        allow(agent).to receive(:manual_availability_update?).and_return(false)
        allow(agent).to receive(:schedule_based_availability_update?).and_return(true)
      end

      context 'when user is in active work schedule' do
        before do
          allow(working_hours_validator).to receive(:valid?).and_return(true)
        end

        it 'returns true' do
          expect(service.send(:end_time_off?, agent)).to be true
        end
      end

      context 'when user is not in active work schedule' do
        before do
          allow(working_hours_validator).to receive(:valid?).and_return(false)
        end

        it 'returns false' do
          expect(service.send(:end_time_off?, agent)).to be false
        end
      end
    end
  end
end
