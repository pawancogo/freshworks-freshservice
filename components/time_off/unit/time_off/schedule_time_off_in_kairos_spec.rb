# frozen_string_literal: true
require_relative '../../lib/time_off/services/schedule_time_off_in_kairos.rb'

class SidekiqWorker
  def self.enqueue(*_args)
  end
end

module Scheduler
  class KairosScheduler
  end
end

RSpec.describe TimeOff::Services::ScheduleTimeOffInKairos, type: :unit do
  let(:time_off) { double('TimeOff::Request', id: 1, start_date: Time.now.getlocal, end_date: Time.now.getlocal + 86400, account_id: 123) }
  let(:service) { described_class.new(time_off: time_off, only_end: only_end) }
  let(:only_end) { false }

  before do
    allow(SidekiqWorker).to receive(:enqueue)
    stub_const('KairosWrapper::HIGH_RPM', 'high_rpm')
  end

  describe '#call' do
    context 'when only_end is false' do
      it 'schedules both start and end dates in Kairos' do
        service.call

        expect(SidekiqWorker).to have_received(:enqueue).with(
          Scheduler::KairosScheduler,
          hash_including(
            method: 'enque_job', id: time_off.id, scheduled_time: time_off.start_date.iso8601, partition: 'high_rpm',
            webhook_params: { account_id: time_off.account_id, version: time_off.start_date.to_i, to_invoke: 'start_time_off_availability_update' }
          )
        )
        expect(SidekiqWorker).to have_received(:enqueue).with(
          Scheduler::KairosScheduler,
          hash_including(
            method: 'enque_job', id: time_off.id, scheduled_time: time_off.end_date.iso8601, partition: 'high_rpm',
            webhook_params: { account_id: time_off.account_id, version: time_off.end_date.to_i, to_invoke: 'end_time_off_availability_update' }
          )
        )
      end
    end

    context 'when only_end is true' do
      let(:only_end) { true }

      it 'schedules only the end date in Kairos' do
        service.call

        expect(SidekiqWorker).to have_received(:enqueue).with(
          Scheduler::KairosScheduler,
          hash_including(
            method: 'enque_job', id: time_off.id, scheduled_time: time_off.end_date.iso8601, partition: 'high_rpm',
            webhook_params: { account_id: time_off.account_id, version: time_off.end_date.to_i, to_invoke: 'end_time_off_availability_update' }
          )
        )
      end
    end
  end
end
