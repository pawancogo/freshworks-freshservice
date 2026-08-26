# frozen_string_literal: true
require "#{ROOT}/lib/agent_availability/shard_job_processor"
RSpec.describe AgentAvailability::ShardJobProcessor, type: :unit do
  let(:shard) { 'shard_1' }
  let(:time_score) { 12345 }
  let(:time) { Time.utc(2025, 5, 5, 10, 0, 0) }
  let(:job_tracker_class) { class_double('JobStatusTracker') }

  subject(:processor) { described_class.new(shard: shard, time_score: time_score, time: time, job_tracker: job_tracker_class) }

  before do
    allow(job_tracker_class).to receive(:shard_already_processed?).and_return(false)
    allow(job_tracker_class).to receive(:mark_shard_as_processed)

    stub_const('GlobalSidekiqWorker', class_double('GlobalSidekiqWorker').as_stubbed_const)
    stub_const('AgentAvailability::Account::JobEnqueuer', class_double('AgentAvailability::Account::JobEnqueuer').as_stubbed_const)
    allow(GlobalSidekiqWorker).to receive(:enqueue)

    stub_const('TimezoneDayBoundaryValidator', Class.new)
    allow(TimezoneDayBoundaryValidator).to receive(:near_start_or_end_of_day?).and_return(false)
  end

  describe '#initialize' do
    it 'initialize with arguments provided' do
      expect(processor.shard).to eq(shard)
      expect(processor.time_score).to eq(time_score)
      expect(processor.time).to eq(time)
    end
  end

  describe '#call' do
    context 'when the shard has already been processed' do
      before do
        allow(job_tracker_class).to receive(:shard_already_processed?).and_return(true)
      end

      it 'does not enqueue any jobs and mark shard as processed again' do
        processor.call
        expect(GlobalSidekiqWorker).not_to have_received(:enqueue)
        expect(job_tracker_class).not_to have_received(:mark_shard_as_processed)
      end
    end

    context 'when the shard has not been processed' do
      before do
        allow(job_tracker_class).to receive(:shard_already_processed?).and_return(false)
      end

      context '#workday jobs' do
        it 'enqueues workday jobs for both on and off job types' do
          processor.call
          %i[on off].each do |job_type|
            expect(GlobalSidekiqWorker).to have_received(:enqueue).with(AgentAvailability::Account::JobEnqueuer,
             { time_score: time_score, job_type: job_type, day_type: :workday, shard: shard, time: time }
             )
          end
        end
      end

      context '#holiday jobs' do
        it 'enqueues holiday jobs when cur time is near the start or end of the day in any timezone' do
          allow(processor).to receive(:near_day_boundary_in_any_timezone?).and_return(true)
          processor.call
          %i[on off].each do |job_type|
            expect(GlobalSidekiqWorker).to have_received(:enqueue).with(AgentAvailability::Account::JobEnqueuer,
              { time_score: time_score, job_type: job_type, day_type: :holiday, shard: shard, time: time })
          end
        end

        it 'does not enqueue holiday jobs when curr time is not near the start or end of the day in any timezone' do
          allow(processor).to receive(:near_day_boundary_in_any_timezone?).and_return(false)
          processor.call
          expect(GlobalSidekiqWorker).not_to have_received(:enqueue).with(AgentAvailability::Account::JobEnqueuer, hash_including(day_type: :holiday))
        end
      end

      it 'marks the shard as processed' do
        allow(job_tracker_class).to receive(:shard_already_processed?).and_return(false)
        processor.call
        expect(job_tracker_class).to have_received(:mark_shard_as_processed).with(time_score, shard)
      end
    end
  end

  describe '#near_day_boundary_in_any_timezone?' do
    it 'returns true when cur time is near the start or end of the day in any timezone' do
      allow(TimezoneDayBoundaryValidator).to receive(:near_start_or_end_of_day?).with(time).and_return(true)
      expect(processor.send(:near_day_boundary_in_any_timezone?)).to be true
    end

    it 'returns false when curr time is not near the start or end of the day in any timezone' do
      allow(TimezoneDayBoundaryValidator).to receive(:near_start_or_end_of_day?).with(time).and_return(false)
      expect(processor.send(:near_day_boundary_in_any_timezone?)).to be false
    end
  end

  describe '#job_params' do
    it 'returns the correct job parameters for holiday job' do
      result = processor.send(:job_params, :holiday, :off)

      expect(result).to eq(time_score: time_score, job_type: :off, day_type: :holiday, shard: shard, time: time)
    end

    it 'returns the correct job parameters for workday job' do
      result = processor.send(:job_params, :workday, :off)

      expect(result).to eq(time_score: time_score, job_type: :off, day_type: :workday, shard: shard, time: time)
    end
  end
end
