# frozen_string_literal: true
require "#{ROOT}/lib/agent_availability/shard_jobs_enqueue_handler"
RSpec.describe AgentAvailability::ShardJobsEnqueueHandler, type: :unit do
  let(:curr_time) { Time.utc(2025, 5, 5, 10, 0, 0) }
  let(:time_score) { 1440 }
  let(:shards) { %w[shard1 shard2] }
  let(:shard_job_processor_instance) { instance_double('ShardJobProcessor', call: true) }

  subject(:handler) { described_class.new(curr_time: curr_time) }

  before do
    stub_const('UtcTimeScoreCalculator', class_double('UtcTimeScoreCalculator').as_stubbed_const)
    stub_const('Sharding', class_double('Sharding').as_stubbed_const)
    stub_const('AgentAvailability::ShardJobProcessor', class_double('ShardJobProcessor').as_stubbed_const)
    stub_const('AgentAvailability::Logger', class_double('AgentAvailability::Logger').as_stubbed_const)
    stub_const('AgentAvailability::Logger', class_double('AgentAvailability::Logger').as_stubbed_const)
    allow(shard_job_processor_instance).to receive(:call)
    allow(UtcTimeScoreCalculator).to receive(:weekly_score).and_return(time_score)
    allow(Sharding).to receive(:all_shards).and_return(shards)
    allow(AgentAvailability::Logger).to receive(:error)
  end

  describe '#initialize' do
    it 'sets curr_time and calculates time_score' do
      expect(handler.curr_time).to eq(curr_time)
      expect(handler.time_score).to eq(time_score)
    end
  end

  describe '#call' do
    context 'when all shard jobs succeed' do
      it 'calls ShardJobProcessor for each shard and does not raise error' do
        shards.each do |shard|
          expect(ShardJobProcessor).to receive(:new).with(shard: shard, time_score: time_score, time: curr_time)
            .and_return(shard_job_processor_instance)
        end
        expect(shard_job_processor_instance).to receive(:call).twice
        handler.call
      end
    end

    context 'when one shard job fails' do
      let(:error) { StandardError.new('Something went wrong') }

      before do
        allow(ShardJobProcessor).to receive(:new).with(shard: 'shard1', time_score: time_score, time: curr_time)
          .and_return(shard_job_processor_instance)
        allow(ShardJobProcessor).to receive(:new).with(shard: 'shard2', time_score: time_score, time: curr_time)
          .and_raise(error)
      end

      it 'logs error and raises failure exception with failed shard name' do
        expect { handler.call }.to raise_error(StandardError, /Failed to enqueue jobs for shards: shard2/)
        expect(AgentAvailability::Logger).to have_received(:error).with(
          tag: 'AVAILABILITY-UPDATE-JOBS-FAILURE',
          message: 'Error while processing shard: shard2',
          exception: error
        )
      end
    end
  end

  describe '#normalized_time_score' do
    it 'formats time and calls UtcTimeScoreCalculator.weekly_score' do
      formatted = curr_time.strftime('%A %I:%M %p UTC%:z')
      expect(UtcTimeScoreCalculator).to receive(:weekly_score).with(formatted).and_return(1234)

      handler = described_class.new(curr_time: curr_time)
      expect(handler.time_score).to eq(1234)
    end
  end
end
