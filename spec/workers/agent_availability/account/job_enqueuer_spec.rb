# frozen_string_literal: true
require 'rails_helper'
RSpec.describe AgentAvailability::Account::JobEnqueuer, type: :worker do
  let(:args) do
    {
      time: Time.now.utc.iso8601,
      shard: 'shard_001',
      job_type: :on,
      day_type: :workday,
      time_score: 123456
    }
  end

  let(:handler_instance) { instance_double('AgentAvailability::Account::JobEnqueueHandler') }

  before do
    allow(AgentAvailability::Account::JobEnqueueHandler).to receive(:new).with(args: args).and_return(handler_instance)
    allow(AgentAvailability::Logger).to receive(:error)
    allow(AgentAvailability::Logger).to receive(:info)
    allow(handler_instance).to receive(:call)
  end

  describe '#perform' do
    it 'calls JobEnqueueHandler with the correct arguments' do
      described_class.new.perform(args)
      expect(handler_instance).to have_received(:call)
      expect(AgentAvailability::Logger).to have_received(:info).with(
        tag: 'AGENT-AVAILABILITY-PARAMS',
        message: "Agent availability account jobs enqueue params - #{args}"
      )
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
          message: 'Error while enqueuing agent availability update jobs for accounts',
          exception: error
        )
      end
    end
  end
end
