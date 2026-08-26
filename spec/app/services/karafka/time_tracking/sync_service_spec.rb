# frozen_string_literal: true

RSpec.describe Karafka::TimeTracking::SyncService do
  describe '#call' do
    let(:event) { 'some_event' }
    let(:payload) { { id: 1, name: 'Test Payload' } }
    let(:service) { described_class.new(event: event, payload: payload) }

    context 'when the factory returns a valid service' do
      let(:sync_service_instance) { instance_double(Karafka::TimeTracking::TimeEntryService) }

      before do
        allow(Karafka::TimeTracking::SyncServiceFactory).to receive(:build).with(event: event, payload: payload).and_return(sync_service_instance)
        allow(sync_service_instance).to receive(:call).and_return(:success)
      end

      it 'calls the service and returns the result' do
        result = service.call
        expect(result).to eq(:success)
        expect(Karafka::TimeTracking::SyncServiceFactory).to have_received(:build).with(event: event, payload: payload)
        expect(sync_service_instance).to have_received(:call)
      end
    end

    context 'when the factory raises an error' do
      before do
        allow(Karafka::TimeTracking::SyncServiceFactory).to receive(:build).with(event: event, payload: payload).and_raise(ArgumentError, 'Service error')
      end

      it 'raises an error if the service cannot be built' do
        expect { service.call }.to raise_error(ArgumentError, 'Service error')
      end
    end
  end
end
