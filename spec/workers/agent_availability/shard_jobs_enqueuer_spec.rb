# frozen_string_literal: true
require 'rails_helper'

RSpec.describe AgentAvailability::ShardJobsEnqueuer, type: :worker do
  let(:args) { {} }
  let(:curr_time) { Time.zone.now }
  let(:handler_instance) { instance_double('AgentAvailability::ShardJobsEnqueueHandler') }

  before do
    allow(AgentAvailability::ShardJobsEnqueueHandler).to receive(:new).and_return(handler_instance)
    allow(handler_instance).to receive(:call)
    allow(Time).to receive(:zone).and_return(double('zone', now: curr_time))
    allow(AgentAvailability::Logger).to receive(:error)
    allow(AgentAvailability::Logger).to receive(:info)
  end

  describe '#perform' do
    context 'when the job runs successfully' do
      it 'logs the job start' do
        described_class.new.perform(args)
      end

      it 'calls the ShardJobsEnqueueHandler' do
        described_class.new.perform(args)
        expect(AgentAvailability::ShardJobsEnqueueHandler).to have_received(:new)
        expect(handler_instance).to have_received(:call)
        expect(AgentAvailability::Logger).to have_received(:info).with(
          tag: 'AGENT-AVAILABILITY-JOB',
          message: "Job enqueued at #{curr_time}",
        )
      end
    end

    context 'when an error occurs' do
      let(:error) { StandardError.new('Something went wrong') }

      before do
        allow(handler_instance).to receive(:call).and_raise(error)
      end

      it 'logs the exception using the Logger and re-raises it' do
        expect { described_class.new.perform(args) }.to raise_error(StandardError, 'Something went wrong')
        expect(AgentAvailability::Logger).to have_received(:error).with(
          tag: 'AVAILABILITY-UPDATE-JOBS-FAILURE',
          message: 'Failed to enqueue agent availability jobs for shards',
          exception: error
        )
      end
    end
  end
end
