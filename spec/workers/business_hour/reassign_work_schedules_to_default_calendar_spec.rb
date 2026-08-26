# frozen_string_literal: true
require 'spec_helper'
RSpec.describe BusinessHour::ReassignWorkSchedulesToDefaultCalendar do
  it { is_expected.to be_retryable 1 }

  it { is_expected.to be_processed_in :agent_availability_update }

  let(:args) do
    {
      business_calendar_id: 1
    }
  end

  let(:workschedule_reassign_service) { instance_double('Workschedule::ReassignToDefaultCalendar') }

  describe '#perform' do
    before do
      allow(Workschedule::ReassignToDefaultCalendar).to receive(:new).and_return(workschedule_reassign_service)
      allow(workschedule_reassign_service).to receive(:call)
    end

    it 'calls the ReassignToDefaultCalendar service with correct arguments' do
      expect(Workschedule::ReassignToDefaultCalendar).to receive(:new).with(business_calendar_id: args[:business_calendar_id])
      expect(workschedule_reassign_service).to receive(:call)
      described_class.new.perform(args)
    end

    it 'logs the error and re-raises it when error occurs' do
      allow(workschedule_reassign_service).to receive(:call).and_raise(StandardError.new('Something went wrong'))
      expect(Rails.logger).to receive(:tagged).with("WorkscheduleCalendarUpdate - #{Account.current.id}").and_yield
      expect(Rails.logger).to receive(:error).with(/Error while updating work schedules to default calendar/)
      expect { described_class.new.perform(args) }.to raise_error(StandardError, 'Something went wrong')
    end
  end
end
