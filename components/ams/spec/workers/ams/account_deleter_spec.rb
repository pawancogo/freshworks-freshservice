# frozen_string_literal: true
require_relative '../../spec_helper'

describe Ams::AccountDeleter do
  describe 'enqueue' do
    it 'should enqueue worker and increase job size' do
      save_alert_config
      @account.features.alert_management.create
      expect { described_class.enqueue }.to change(described_class.jobs, :size).by(1)
    ensure
      @account.features.alert_management.destroy
    end
  end

  describe '#calling account delete worker' do
    it 'should call account delete service' do
      expect_any_instance_of(Ams::DeleteAccountService).to receive(:initialize).once.and_return('')
      expect_any_instance_of(Ams::DeleteAccountService).to receive(:perform).once.and_return('')
      described_class.new.perform({ account_id: rand(1...10) , ams_config: {} })
    end
  end
end
