# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Erm::EnablementService do
  describe '#NotImplementedError' do
    let(:service) { described_class.new }

    context 'when sync_worker is not defined' do
      it 'raises NotImplementedError' do
        expect { service.send(:sync_worker) }.to raise_error(NotImplementedError)
      end
    end

    context 'when execute_sync is not defined' do
      it 'raises NotImplementedError' do
        expect { service.send(:execute_sync) }.to raise_error(NotImplementedError)
      end
    end

    context 'when sync_with_service? is not defined' do
      it 'raises NotImplementedError' do
        expect { service.send(:sync_with_service?) }.to raise_error(NotImplementedError)
      end
    end

    context 'when module_name is not defined' do
      it 'raises NotImplementedError' do
        expect { service.send(:module_name) }.to raise_error(NotImplementedError)
      end
    end
  end

  describe '#erm_sync_for_current_account' do
    let(:service) { described_class.new }
    let(:features) { ['test_feature'] }
    let(:account) { Account.current }
    let(:args) { { enable: true, features: features } }

    before do
      allow(service).to receive(:features).and_return(features)
      allow(service).to receive(:current_account).and_return(account)
      allow(service).to receive(:args).and_return(args)
      allow(service).to receive(:enable).and_return(args[:enable])
      allow(service).to receive(:sync_with_service?).and_return(false)
      allow(service).to receive(:enable_temp_flag)
      allow(service).to receive(:clear_temp_flag)
      allow(service).to receive(:execute_sync)
      allow(service).to receive(:module_name).and_return('Test Service')
    end

    context 'when account type is valid for the feature' do
      before { allow(Erm.config).to receive(:features).and_return({ features.first => { 'account_type' => 'itsm' } }) }

      it 'enables the feature when enable is true' do
        expect(service).to receive(:enable_temp_flag)
        service.send(:erm_sync_for_current_account)
      end

      it 'clears the feature when enable is false' do
        allow(service).to receive(:enable).and_return(false)
        expect(service).to receive(:clear_temp_flag)
        service.send(:erm_sync_for_current_account)
      end

      it 'executes sync if sync_with_service? is true' do
        allow(service).to receive(:sync_with_service?).and_return(true)
        expect(service).to receive(:execute_sync).with(args)
        service.send(:erm_sync_for_current_account)
      end
    end

    context 'when account type is invalid for the feature' do
      before { allow(Erm.config).to receive(:features).and_return({ features.first => { 'account_type' => 'msp' } }) }

      it 'raises an error with appropriate message' do
        error_message = "Invalid account type for #{features.first} for account #{account.id} of type #{account.mode}"
        expect(service).not_to receive(:enable_temp_flag)
        expect(service).not_to receive(:clear_temp_flag)
        expect(Rails.logger).to receive(:error).with(/\[Test Service-ERM-Failed\] Account: #{account.id}, Error: #{error_message}/)
        service.send(:erm_sync_for_current_account)
      end
    end
  end
end
