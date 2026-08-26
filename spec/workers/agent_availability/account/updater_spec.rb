# frozen_string_literal: true
require 'spec_helper'
RSpec.describe AgentAvailability::Account::Updater, type: :worker do
  let(:args) do
    {
      account_id: 1,
      business_calendar_ids: [1, 2, 3],
      job_type: :on,
      day_type: :workday,
      time_score: 1234
    }
  end

  let(:handler_instance) { instance_double('AgentAvailability::Account::UpdateHandler') }

  before do
    allow(AgentAvailability::Account::UpdateHandler).to receive(:new).with(business_calendar_ids: args[:business_calendar_ids]).and_return(handler_instance)
    allow(handler_instance).to receive(:call)
    allow(AgentAvailability::Logger).to receive(:error)
    allow(AgentAvailability::Logger).to receive(:info)
    allow(::Account).to receive(:current).and_return(instance_double('Account', id: 1))
  end

  describe '#perform' do
    it 'calls the UpdateHandler with the correct arguments' do
      described_class.new.perform(args)
      expect(AgentAvailability::Account::UpdateHandler).to have_received(:new).with(business_calendar_ids: args[:business_calendar_ids])
      expect(handler_instance).to have_received(:call)
      expect(AgentAvailability::Logger).to have_received(:info).with(
        tag: 'AGENT-AVAILABILITY-PARAMS',
        message: "Agent availability update params - #{args}"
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
          tag: 'AGENT-AVAILABILITY-UPDATE',
          message: 'Error while updating agent availability for account - 1',
          exception: error
        )
      end
    end
  end
end
