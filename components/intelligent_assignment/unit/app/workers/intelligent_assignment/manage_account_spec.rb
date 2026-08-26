# frozen_string_literal: true

require "#{ROOT}/components/intelligent_assignment/app/workers/intelligent_assignment/manage_account.rb"

RSpec.describe IntelligentAssignment::ManageAccount, type: :unit do
  let(:operation) { { operation: 'update' } }
  let(:mock_account_service) { class_double('IntelligentAssignment::RouteIq::AccountService') }

  before do
    stub_const('IntelligentAssignment::RouteIq::AccountService', mock_account_service)
    allow(mock_account_service).to receive(:call).and_return(true)
  end

  describe '#perform' do
    subject { described_class.new }

    context 'when operation is update with payload and options' do
      let(:operation) { { operation: 'update', payload: { domain_name: 'new.freshservice.com' }, options: { user_id: 456 } } }

      it 'calls RouteIq::AccountService with update operation, payload and options' do
        expect(IntelligentAssignment::RouteIq::AccountService).to receive(:call).with(
          operation: 'update',
          payload: { domain_name: 'new.freshservice.com' },
          options: { user_id: 456 }
        )
        subject.perform(operation)
      end
    end

    context 'when operation is update with empty payload' do
      let(:operation) { { operation: 'update', payload: {}, options: { user_id: 456 } } }

      it 'calls RouteIq::AccountService with update operation, empty payload and options' do
        expect(IntelligentAssignment::RouteIq::AccountService).to receive(:call).with(
          operation: 'update',
          payload: {},
          options: { user_id: 456 }
        )
        subject.perform(operation)
      end
    end

    context 'when operation is delete with empty payload' do
      let(:operation) { { operation: 'delete', payload: {}, options: { user_id: 456 } } }

      it 'calls RouteIq::AccountService with delete operation, empty payload and options' do
        expect(IntelligentAssignment::RouteIq::AccountService).to receive(:call).with(
          operation: 'delete',
          payload: {},
          options: { user_id: 456 }
        )
        subject.perform(operation)
      end
    end

    context 'when operation is get without payload' do
      let(:operation) { { operation: 'get', options: { user_id: 456 } } }

      it 'calls RouteIq::AccountService with get operation, nil payload and options' do
        expect(IntelligentAssignment::RouteIq::AccountService).to receive(:call).with(
          operation: 'get',
          payload: nil,
          options: { user_id: 456 }
        )
        subject.perform(operation)
      end
    end

    context 'when service raises an error' do
      let(:operation) { { operation: 'update', payload: { domain_name: 'test.freshservice.com' }, options: { user_id: 456 } } }
      let(:error) { StandardError.new('API connection failed') }

      before do
        allow(IntelligentAssignment::RouteIq::AccountService).to receive(:call).and_raise(error)
      end

      it 're-raises the error' do
        expect { subject.perform(operation) }.to raise_error(StandardError, 'API connection failed')
      end
    end

    context 'when options is nil' do
      let(:operation) { { operation: 'update', payload: { domain_name: 'test.com' }, options: nil } }

      it 'calls AccountService with nil options' do
        expect(IntelligentAssignment::RouteIq::AccountService).to receive(:call).with(
          operation: 'update',
          payload: { domain_name: 'test.com' },
          options: nil
        )

        subject.perform(operation)
      end
    end

    context 'when options is empty hash' do
      let(:operation) { { operation: 'delete', payload: {}, options: {} } }

      it 'calls AccountService with empty options' do
        expect(IntelligentAssignment::RouteIq::AccountService).to receive(:call).with(
          operation: 'delete',
          payload: {},
          options: {}
        )

        subject.perform(operation)
      end
    end

    context 'testing with all operation types' do
      it 'calls RouteIq::AccountService with correct parameters for delete operation' do
        delete_operation = { operation: 'delete', payload: { account_id: 123 }, options: { user_id: 456 } }
        expect(IntelligentAssignment::RouteIq::AccountService).to receive(:call).with(
          operation: 'delete',
          payload: { account_id: 123 },
          options: { user_id: 456 }
        )
        subject.perform(delete_operation)
      end
    end
  end
end
