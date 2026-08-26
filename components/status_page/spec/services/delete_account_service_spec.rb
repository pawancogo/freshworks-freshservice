# frozen_string_literal: true

require_relative '../spec_helper'

RSpec.describe StatusPage::DeleteAccountService, type: :service do
  describe '#call' do
    before(:each) do
      allow_any_instance_of(StatusPage::ProxyService).to receive(:perform)
    end

    context 'when status_page_id is nil' do
      it 'does nothing' do
        expect_any_instance_of(StatusPage::ProxyService).not_to receive(:initialize)
        described_class.call(status_page_account_id: nil)
      end
    end
    context 'when status_page_id is provided' do
      it 'calls proxy service' do
        id = Faker::Number.number(digits: 8)
        expect_any_instance_of(StatusPage::ProxyService).to receive(:initialize).with({}, "#{StatusPage::Constants::ENDPOINTS[:account]}/#{id}", :DELETE)
        described_class.call(status_page_account_id: id)
      end
    end
  end
end
