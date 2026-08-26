# frozen_string_literal: true

RSpec.describe Karafka::Approval::SyncService do
  describe '#call' do
    let(:event) { 'approval_create' }
    let(:model) { { id: 1, name: 'Test Approval' } }
    let(:model_changes) { { name: ['Old Name', 'New Name'] } }
    let(:associations) { { approvable: { id: 1234 } } }
    let(:action_epoch) { Time.now.to_f }
    let(:service) { described_class.new(event: event, model: model, model_changes: model_changes, associations: associations, action_epoch: action_epoch) }

    before do
      # Mocking the SyncServiceFactory
      allow(Karafka::Approval::SyncServiceFactory).to receive(:build).and_return(service_instance)
    end

    context 'when the factory returns a valid service' do
      let(:service_instance) { instance_double('Karafka::Approval::SomeService') }

      before do
        allow(service_instance).to receive(:call).and_return(:success)
      end

      it 'calls the service and returns the result' do
        result = service.call

        expect(result).to eq(:success)
        expect(Karafka::Approval::SyncServiceFactory).to have_received(:build).with(
          event: event,
          model: model,
          model_changes: model_changes,
          associations: associations,
          action_epoch: action_epoch
        )
      end
    end

    context 'when the factory raises an error' do
      let(:service_instance) { nil } # Simulating the case where build returns nil

      it 'raises an error if the service cannot be built' do
        allow(Karafka::Approval::SyncServiceFactory).to receive(:build).and_raise(ArgumentError, 'Service error')

        expect { service.call }.to raise_error(ArgumentError, 'Service error')
      end
    end
  end
end
