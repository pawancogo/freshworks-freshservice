# frozen_string_literal: true
require "#{ROOT}/lib/service_objects/work_schedule/assign_default_calendar"
RSpec.describe ServiceObjects::WorkSchedule::AssignDefaultCalendar, type: :unit do
  let(:account) { instance_double('Account', default_business_calendar: default_calendar, work_schedules: work_schedules, business_calendar: business_calendar) }
  let(:custom_calendar) { instance_double('BusinessCalendar', id: 2) }
  let(:default_calendar) { instance_double('BusinessCalendar', id: 1) }
  let(:business_calendar) { instance_double('BusinessCalendarAssociation') }
  let(:work_schedule) { instance_double('WorkSchedule', business_calendar_id: custom_calendar.id) }
  let(:work_schedules_array) { [work_schedule] }
  let(:work_schedules) { instance_double('WorkScheduleAssociation') }
  let(:custom_calendar_ids) { [custom_calendar.id] }
  let(:custom_calendars) { [custom_calendar] }

  let(:service) { described_class.new(account: account, business_calendar_ids: custom_calendar_ids) }

  describe '#perform' do
    context 'when there are work schedules with custom calendars' do
      before do
        allow(work_schedules).to receive(:where).with(business_calendar_id: custom_calendar_ids).and_return(work_schedules_array)
        allow(work_schedules_array).to receive(:find_each).and_yield(work_schedule)
        allow(work_schedule).to receive(:update!).with(business_calendar_id: default_calendar.id)
      end

      it 'assigns the default calendar to each work schedule' do
        expect(work_schedule).to receive(:update!).with(business_calendar_id: default_calendar.id)
        service.perform
      end
    end

    context 'when there are no work schedules with custom calendars' do
      before do
        allow(work_schedules).to receive(:where).with(business_calendar_id: custom_calendar_ids).and_return([])
        allow_any_instance_of(Array).to receive(:find_each).and_return(nil)
      end

      it 'does not update any work schedules' do
        expect(work_schedule).not_to receive(:update!)
        service.perform
      end
    end
  end

  describe '#work_schedules_with_custom_calendar' do
    it 'returns work schedules that do not have the default calendar assigned' do
      allow(work_schedules).to receive(:where).with(business_calendar_id: custom_calendar_ids).and_return(work_schedules_array)
      result = service.send(:work_schedules_with_custom_calendar)
      expect(result).to eq(work_schedules_array)
    end
  end

  describe '#assign_default_calendar' do
    it 'updates the work schedule with the default_calendar_id' do
      allow(work_schedule).to receive(:update!).with(business_calendar_id: default_calendar.id)

      service.send(:assign_default_calendar, work_schedule)
      expect(work_schedule).to have_received(:update!).with(business_calendar_id: default_calendar.id)
    end
  end

  describe '#default_business_calendar_id' do
    it 'returns the id of the default business calendar' do
      expect(service.send(:default_business_calendar_id)).to eq(1)
    end
  end

  describe '#non_default_calendar_ids' do
    it 'returns ids of non-default calendars' do
      allow(business_calendar).to receive_message_chain(:where, :not).and_return(custom_calendars)
      allow(custom_calendars).to receive(:ids).and_return(custom_calendar_ids)
      expect(service.send(:non_default_calendar_ids)).to eq(custom_calendar_ids)
    end
  end

  describe '#custom_calendar_ids' do
    context 'when business_calendar_ids is provided' do
      let(:service) { described_class.new(account: account, business_calendar_ids: [2, 3]) }

      it 'returns the provided business_calendar_ids' do
        expect(service.send(:custom_calendar_ids)).to eq([2, 3])
      end
    end

    context 'when business_calendar_ids is not provided' do
      let(:service) { described_class.new(account: account, business_calendar_ids: nil) }
      before do
        allow(business_calendar).to receive_message_chain(:where, :not).and_return(custom_calendars)
        allow(custom_calendars).to receive(:ids).and_return(custom_calendar_ids)
      end

      it 'returns non-default calendar IDs' do
        expect(service.send(:custom_calendar_ids)).to eq(custom_calendar_ids)
      end
    end
  end
end
