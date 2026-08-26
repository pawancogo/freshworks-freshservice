# frozen_string_literal: true
require_relative '../../lib/time_off/public/update_availability.rb'

RSpec.describe TimeOff::Public::UpdateAvailability, type: :unit do
  before do
    stub_const('SidekiqWorker', Class.new do
      def self.enqueue(*_args)
      end
    end)

    stub_const('TimeOff::Services::UpdateAvailability', Class.new do
      def self.call(*_args)
      end
    end)

  end

  describe '#call' do
    let(:time_off_id) { 1 }
    let(:type) { 'start' }
    let(:version) { 1234567890 }
    let(:account_id) { 42 }
    let(:update_availability_validator_class) { double('TimeOff::UpdateAvailabilityValidator') }
    let(:service) { described_class.new(time_off_id: time_off_id, type: type, version: version, account_id: account_id, update_availability_validator_class: update_availability_validator_class) }

    before do
      allow(update_availability_validator_class).to receive(:validate!).with(time_off_id: time_off_id, type: type, version: version).and_return(true)
    end

    context 'when queue is false' do

      it 'calls the UpdateAvailability service with correct arguments' do
        expect(TimeOff::Services::UpdateAvailability).to receive(:call).with(
          time_off_id: time_off_id,
          type: type,
          version: version
        )

        service.call
      end
    end

    context 'when an exception occurs' do
      let(:error) { StandardError.new('Test error') }
      let(:logger) { class_double('AgentAvailability::Logger').as_stubbed_const }

      before do
        allow(TimeOff::Services::UpdateAvailability).to receive(:call).and_raise(error)
        allow(logger).to receive(:error)
      end

      it 'logs the exception and returns nil' do
        result = service.call

        expect(result).to be_nil
        expect(logger).to have_received(:error).with(
          tag: 'TIME-OFF-AVAILABILITY-UPDATE',
          message: 'Error in Public::UpdateAvailability service',
          exception: error
        )
      end

      it 'logs the exception for end type' do
        allow(update_availability_validator_class).to receive(:validate!).with(time_off_id: time_off_id, type: 'end', version: version).and_return(true)
        end_service = described_class.new(time_off_id: time_off_id, type: 'end', version: version, account_id: account_id, update_availability_validator_class: update_availability_validator_class)

        result = end_service.call

        expect(result).to be_nil
        expect(logger).to have_received(:error).with(
          tag: 'TIME-OFF-AVAILABILITY-UPDATE',
          message: 'Error in Public::UpdateAvailability service',
          exception: error
        )
      end
    end
  end
end
