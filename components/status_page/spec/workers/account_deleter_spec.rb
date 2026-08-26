# frozen_string_literal: true

require_relative '../spec_helper'

describe StatusPage::AccountDeleter do
  let(:status_page_account_id) { Faker::Number.number(digits: 8).to_i }

  describe 'sidekiq options' do
    it { is_expected.to be_processed_in :status_page_cleanup }
    it { is_expected.to be_retryable 3 }
  end

  describe '#enqueue' do
    it 'should enqueue worker and increase job size' do
      expect { described_class.enqueue(status_page_account_id) }.to change(described_class.jobs, :size).by(1)
    end
  end

  describe '#perform' do
    it 'should call account delete service' do
      expect(StatusPage::DeleteAccountService).to receive(:call).with(status_page_account_id: nil)
      subject.perform(status_page_account_id: nil)
    end

    it 'should call account delete service with valid status page account id' do
      expect(StatusPage::DeleteAccountService).to receive(:call).with(status_page_account_id: status_page_account_id)
      subject.perform(status_page_account_id: status_page_account_id)
    end
  end
end
