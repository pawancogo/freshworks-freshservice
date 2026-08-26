# frozen_string_literal: true

RSpec.describe Workspaces::UserCacheClearWorker, type: :worker, account_mode: :msp do
  describe 'sidekiq options' do
    it { is_expected.to be_processed_in :workspace }
    it { is_expected.to be_retryable 1 }
  end

  describe '#perform' do
    it 'calls the UserCacheClearHandler' do
      expect(Workspaces::UserCacheClearHandler).to receive(:call)
      subject.perform({})
    end
  end
end
