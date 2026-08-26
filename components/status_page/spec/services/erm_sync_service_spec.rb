# frozen_string_literal: true

require_relative '../spec_helper'

RSpec.describe StatusPage::ErmSyncService, type: :service do
  let(:account_id) { Faker::Number.number(digits: 5).to_i }

  before do
    allow_any_instance_of(StatusPage::ProxyService).to receive(:perform)
  end

  describe '#call' do

    it 'calls ProxyService with the correct arguments' do
      allow(subject).to receive(:status_page_account_config).and_return(account_id: account_id)
      allow(subject).to receive(:status_page_temp_flags).and_return({ flag_key: 'flag_value' })
      expected_payload = { flags: { flag_key: 'flag_value' } }
      expected_url = StatusPage::Constants::ENDPOINTS[:erm_sync] % { account_id: account_id }

      expect_any_instance_of(StatusPage::ProxyService).to receive(:initialize).with(expected_payload, expected_url, :PUT)
      subject.call
    end

    it 'calls ProxyService with account as nil' do
      allow(subject).to receive(:status_page_account_config).and_return(nil)
      allow(subject).to receive(:status_page_temp_flags).and_return({ flag_key: 'flag_value' })

      expect_any_instance_of(StatusPage::ProxyService).not_to receive(:initialize)
      subject.call
    end

    it 'calls ProxyService with flags as empty hash' do
      allow(subject).to receive(:status_page_account_config).and_return(account_id: account_id)
      allow(subject).to receive(:status_page_temp_flags).and_return({})
      expected_payload = { flags: { } }
      expected_url = StatusPage::Constants::ENDPOINTS[:erm_sync] % { account_id: account_id }

      expect_any_instance_of(StatusPage::ProxyService).to receive(:initialize).with(expected_payload, expected_url, :PUT)
      subject.call
    end
  end
end
