# frozen_string_literal: true
require_relative '../../lib/time_off/services/request_callbacks_service.rb'

RSpec.describe TimeOff::Services::RequestCallbacksService, type: :unit do
  let(:request) { double('Request', id: 1, account_id: 1, start_date: Time.now.getlocal - 86400, end_date: Time.now.getlocal + 86400, started?: true, past_time_off?: false) }

  before do
    stub_const('ApplicationService', Class.new)
    stub_const('Account', Class.new)
    stub_const('RedisKeys', Class.new)
    stub_const('BaseRedis', Class.new)

    stub_const('TimeOff::Services::UpdateRedis', Class.new)
    stub_const('TimeOff::Services::ScheduleTimeOffInKairos', Class.new)
    stub_const('TimeOff::Services::UpdateAvailability', Class.new)
    stub_const('TimeOff::Services::RemoveFromRedis', Class.new)

    allow(TimeOff::Services::UpdateRedis).to receive(:call)
    allow(TimeOff::Services::ScheduleTimeOffInKairos).to receive(:call)
    allow(TimeOff::Services::UpdateAvailability).to receive(:call)
    allow(TimeOff::Services::RemoveFromRedis).to receive(:call)
  end

  describe '.handle_after_commit' do
    context 'when action is :create' do
      it 'schedules jobs and updates user availability' do
        described_class.handle_after_commit(request, :create)

        expect(TimeOff::Services::UpdateRedis).to have_received(:call).with(time_off: request, account_id: request.account_id)
        expect(TimeOff::Services::ScheduleTimeOffInKairos).to have_received(:call).with(time_off: request, only_end: request.started?)
        expect(TimeOff::Services::UpdateAvailability).to have_received(:call).with(time_off_id: request.id, type: 'start', version: request.start_date.to_i)
      end
    end

    context 'when time off is in the past' do
      it 'does not schedule jobs' do
        allow(request).to receive(:past_time_off?).and_return(true)
        described_class.handle_after_commit(request, :create)
        expect(TimeOff::Services::ScheduleTimeOffInKairos).not_to have_received(:call)
      end
    end

    context 'when action is :update' do
      it 'schedules jobs and updates user availability' do
        described_class.handle_after_commit(request, :update)

        expect(TimeOff::Services::UpdateRedis).to have_received(:call).with(time_off: request, account_id: request.account_id)
        expect(TimeOff::Services::ScheduleTimeOffInKairos).to have_received(:call).with(time_off: request, only_end: request.started?)
        expect(TimeOff::Services::UpdateAvailability).to have_received(:call).with(time_off_id: request.id, type: 'start', version: request.start_date.to_i)
      end
    end

    context 'when action is :destroy' do
      it 'removes the Redis key' do
        described_class.handle_after_commit(request, :destroy)

        expect(TimeOff::Services::RemoveFromRedis).to have_received(:call).with(time_off: request, account_id: request.account_id)
      end
    end
  end

  describe '.schedule_jobs' do
    it 'calls the ScheduleTimeOffInKairos service' do
      described_class.send(:schedule_jobs, request)

      expect(TimeOff::Services::ScheduleTimeOffInKairos).to have_received(:call).with(time_off: request, only_end: request.started?)
    end
  end

  describe '.update_user_availability' do
    it 'calls the UpdateAvailability service' do
      described_class.send(:update_user_availability, request)

      expect(TimeOff::Services::UpdateAvailability).to have_received(:call).with(time_off_id: request.id, type: 'start', version: request.start_date.to_i)
    end
  end

  describe '.remove_redis_key' do
    it 'calls the RemoveFromRedis service' do
      described_class.send(:remove_redis_key, request)

      expect(TimeOff::Services::RemoveFromRedis).to have_received(:call).with(time_off: request, account_id: request.account_id)
    end
  end

  describe '.update_redis_key' do
    it 'calls the UpdateRedis service' do
      described_class.send(:update_redis_key, request)

      expect(TimeOff::Services::UpdateRedis).to have_received(:call).with(time_off: request, account_id: request.account_id)
    end
  end
end
