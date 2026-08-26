# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ProcessPurgeAssetCandidates do
  it { is_expected.to be_processed_in :destroy_cmdb }
  it { is_expected.to be_retryable 1 }

  describe 'enqueue' do
    it 'should enqueue PurgeAssetCandidateWorker for AMS & SA enabled accounts' do
      allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
      allow_any_instance_of(Account).to receive(:has_features?).with([:alert_management, :service_awareness]).and_return(true)
      Sidekiq::Testing.fake! do
        initial_queue_size = Sidekiq::Queues.jobs_by_queue['cleanup'].size
        ProcessPurgeAssetCandidates.new.perform({})
        current_queue_size = Sidekiq::Queues.jobs_by_queue['cleanup'].size
        expect(current_queue_size).to be > initial_queue_size
      end
    end

    it 'should not enqueue PurgeAssetCandidateWorker for accounts with no AMS enabled' do
      allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
      allow_any_instance_of(Account).to receive(:features_included?).with(:alert_management).and_return(false)
      expect(SidekiqWorker).to receive(:enqueue).with(PurgeAssetCandidateWorker, { account_id: @account.id }).never
      ProcessPurgeAssetCandidates.new.perform({})
    end

    it 'should not enqueue PurgeAssetCandidateWorker for non SA accounts' do
      allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
      allow_any_instance_of(Account).to receive(:features_included?).with(:service_awareness).and_return(false)
      expect(SidekiqWorker).to receive(:enqueue).with(PurgeAssetCandidateWorker, { account_id: @account.id }).never
      ProcessPurgeAssetCandidates.new.perform({})
    end

    it 'should not enqueue PurgeAssetCandidateWorker for Sandbox accounts' do
      allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(true)
      @account.features.service_awareness.destroy
      expect(SidekiqWorker).to receive(:enqueue).with(PurgeAssetCandidateWorker, { account_id: @account.id }).never
      ProcessPurgeAssetCandidates.new.perform({})
    end
  end
end
