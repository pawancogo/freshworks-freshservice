# frozen_string_literal: true

require "#{ROOT}/components/intelligent_assignment/lib/intelligent_assignment/public/find_agent_service"

RSpec.describe IntelligentAssignment::Public::FindAgentService, type: :unit do
  let(:payload) { { module_type: 'ticket', entity_ids: [1, 2, 3] } }
  let(:path) { 'suggest-agents' }

  let(:mock_validator_instance) { instance_double('ServiceValidators::FindAgentValidator') }
  let(:mock_validator_class) { class_double('IntelligentAssignment::ServiceValidators::FindAgentValidator') }

  let(:mock_service_class) { class_double('IntelligentAssignment::RouteIq::FindAgentService') }

  subject do
    described_class.new(
      payload: payload,
      path: path,
      service: mock_service_class
    )
  end

  before do
    stub_const('Rails', double('Rails').tap do |rails|
      allow(rails).to receive(:logger).and_return(double('Logger').tap do |logger|
        allow(logger).to receive(:info)
      end)
    end)

    stub_const('IntelligentAssignment::ServiceValidators::FindAgentValidator', mock_validator_class)
    allow(mock_validator_class).to receive(:new).and_return(mock_validator_instance)
  end

  describe '#initialize' do
    it 'assigns payload, path, and service' do
      expect(subject.payload).to eq(payload)
      expect(subject.path).to eq(path)
      expect(subject.service).to eq(mock_service_class)
    end
  end

  describe '#call' do
    context 'when validator is valid' do
      before do
        allow(mock_validator_instance).to receive(:valid?).and_return(true)
      end

      it 'calls the service with payload and path' do
        expect(mock_service_class).to receive(:call).with(payload: payload, path: path).and_return({ success: true })
        expect(subject.call).to eq({ success: true })
      end
    end

    context 'when validator is not valid' do
      before do
        allow(mock_validator_instance).to receive(:valid?).and_return(false)
      end

      it 'raises ArgumentError' do
        expect { subject.call }.to raise_error(ArgumentError, 'Invalid parameters for FindAgentService')
      end
    end

    context 'when service raises an error' do
      let(:error) { StandardError.new('Something went wrong') }

      before do
        allow(mock_validator_instance).to receive(:valid?).and_return(true)
        allow(mock_service_class).to receive(:call).and_raise(error)
      end

      it 're-raises the original error' do
        expect { subject.call }.to raise_error(StandardError, 'Something went wrong')
      end
    end
  end
end
