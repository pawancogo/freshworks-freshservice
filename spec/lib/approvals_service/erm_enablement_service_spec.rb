# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ApprovalsService::ErmEnablementService do
  describe '#perform' do
    let(:service) { described_class.new }

    describe '#update_offset_and_requeue' do
      let(:service) { described_class.new }

      it 'returns false if account_count is less than DEFAULT_ACCOUNT_LIMIT' do
        result = service.send(:update_offset_and_requeue, 1, 299)
        expect(result).to be_falsey
      end

      it 'enqueues ErmSyncWorker with updated account_offset and returns true if account_count is equal to or greater than DEFAULT_ACCOUNT_LIMIT' do
        result = service.send(:update_offset_and_requeue, 1, 300)
        expect(result).to be_truthy
      end
    end

    describe '#erm_sync_for_current_account' do
      let(:service) { described_class.new }

      before do
        @account.make_current
      end

      it 'perform sync if enable is true and all_features_added? is false' do
        allow(service).to receive(:sync_flags)
        allow(service).to receive(:enable).and_return(true)
        allow(service).to receive(:all_features_added?).and_return(false)
        allow(service).to receive(:enable_temp_flag)

        service.send(:erm_sync_for_current_account)

        expect(service).to have_received(:enable_temp_flag)
      end

      it 'perform sync if enable is false and all_features_removed? is false' do
        allow(service).to receive(:sync_flags)
        allow(service).to receive(:enable).and_return(false)
        allow(service).to receive(:all_features_removed?).and_return(false)
        allow(service).to receive(:clear_temp_flag)

        service.send(:erm_sync_for_current_account)

        expect(service).to have_received(:clear_temp_flag)
      end
    end
  end
end
