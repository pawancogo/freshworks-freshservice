# frozen_string_literal: true

require 'spec_helper'

describe Catalog::RteDowngradeWorker, type: :worker do
  let(:account) { @account.make_current }
  let(:service_instance) { instance_double(ServiceCatalog::ServiceObjects::RteDowngradeService) }

  before do
    account.make_current
  end

  describe '#perform' do
    before do
      allow(ServiceCatalog::ServiceObjects::RteDowngradeService).to receive(:new).and_return(service_instance)
      allow(service_instance).to receive(:call)
    end

    context 'when called' do
      it 'calls the RTE downgrade service' do
        expect(ServiceCatalog::ServiceObjects::RteDowngradeService).to receive(:new).and_return(service_instance)
        expect(service_instance).to receive(:call)
        subject.perform
      end

      it 'uses Account.current from tenant context' do
        current_account = nil
        allow(service_instance).to receive(:call) do
          current_account = Account.current
        end
        subject.perform
        expect(current_account).to eq(account)
      end
    end

    context 'when service raises an error' do
      before do
        allow(service_instance).to receive(:call).and_raise(StandardError.new('Test error'))
      end

      it 'allows the error to propagate for Sidekiq retry mechanism' do
        expect { subject.perform }.to raise_error(StandardError, 'Test error')
      end
    end

    context 'when Account.current is not set' do
      before do
        Account.reset_current
      end

      it 'does not raise error immediately' do
        # Service will handle the missing account appropriately
        expect { subject.perform }.not_to raise_error
      end
    end

    context 'when Account.current is missing' do
      before do
        # Ensure Account.current is nil
        Account.reset_current
      end

      it 'does not raise an immediate error' do
        # Assuming service does internal error handling or logging
        expect { subject.perform }.not_to raise_error
      end
    end
  end

  describe 'sidekiq configuration' do
    it 'uses correct queue' do
      expect(described_class.sidekiq_options['queue']).to eq(:catalog_item_form)
    end

    it 'has retry set to 1' do
      expect(described_class.sidekiq_options['retry']).to eq(1)
    end

    it 'inherits from BaseWorker' do
      expect(described_class.superclass).to eq(BaseWorker)
    end
  end
end
