# frozen_string_literal: true

require 'spec_helper'
RSpec.describe BusinessHour::UpdateAgentsAvailability do
  it { is_expected.to be_retryable 1 }

  it { is_expected.to be_processed_in :agent_availability_update }

  let(:args) do
    {
      business_calendar_id: 1
    }
  end

  let(:agents_availability_updater) { instance_double('AgentsAvailabilityUpdater') }

  describe '#perform' do
    before do
      allow(::BusinessHour::AgentsAvailabilityUpdater).to receive(:new).and_return(agents_availability_updater)
      allow(agents_availability_updater).to receive(:call)
    end

    it 'calls the AgentsAvailabilityUpdater service with correct arguments' do
      expect(::BusinessHour::AgentsAvailabilityUpdater).to receive(:new).with(business_calendar_id: args[:business_calendar_id])
      expect(agents_availability_updater).to receive(:call)
      described_class.new.perform(args)
    end

    it 'logs the error and re-raises it when error occurs' do
      allow(agents_availability_updater).to receive(:call).and_raise(StandardError.new('Something went wrong'))
      expect(Rails.logger).to receive(:tagged).with('AGENT-AVAILABILITY-UPDATE').and_yield
      expect(Rails.logger).to receive(:error).with(/Error while updating availability of agents for account/)
      expect { described_class.new.perform(args) }.to raise_error(StandardError, 'Something went wrong')
    end
  end
end
