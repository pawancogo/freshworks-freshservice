# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe StatusPage::Migrations::ImportService, type: :serviceobject do
  include WorkspaceHelper

  let(:fst_account_id) { Faker::Number.number(digits: 8).to_i }
  let(:redis_key) { format(Redis::RedisKeys::FRESHSTATUS_MIGRATION_SYNC, account_id: @account.id) }
  let(:import_status) { BaseRedis.get_full_hash(redis_key) }
  subject { described_class.new(fst_account_id: fst_account_id) }

  describe '#call' do
    before do
      allow(StatusPage::Migrations::AccountDataExportService).to receive(:call)
      allow(StatusPage::Migrations::AgentsImportService).to receive(:call)
      allow(StatusPage::Migrations::ServicesImportService).to receive(:call)
      allow(StatusPage::Migrations::TicketsImportService).to receive(:call)
      allow(StatusPage::Migrations::MaintenanceImportService).to receive(:call)
      allow(StatusPage::Migrations::CannedResponsesImportService).to receive(:call)
    end

    it 'sets up pre-migration setup' do
      expect(Current::StatusPage).to receive(:fst_data_migration!)
      expect(EmailNotification).to receive(:disable_notification).with(Account.current)
      subject.call
    end

    it 'migrates data' do
      expect(StatusPage::Migrations::AccountDataExportService).to receive(:call).with(fst_account_id: fst_account_id)
      expect(StatusPage::Migrations::AgentsImportService).to receive(:call).with(fst_account_id: fst_account_id, import_status: import_status)
      expect(StatusPage::Migrations::ServicesImportService).to receive(:call).with(fst_account_id: fst_account_id, import_status: import_status)
      expect(StatusPage::Migrations::TicketsImportService).to receive(:call).with(fst_account_id: fst_account_id, import_status: import_status)
      expect(StatusPage::Migrations::MaintenanceImportService).to receive(:call).with(fst_account_id: fst_account_id, import_status: import_status)
      expect(StatusPage::Migrations::CannedResponsesImportService).to receive(:call).with(fst_account_id: fst_account_id, import_status: import_status)
      subject.call
    end

    context 'when email customisation is enabled' do

      it 'imports email configurations' do
        expect(StatusPage::Migrations::EmailConfigsImportService).to receive(:call).with(fst_account_id: fst_account_id, import_status: import_status)
        subject.call
      end
    end

    it 'cleans up after migration' do
      expect(BaseRedis).to receive(:set_expiry).with(redis_key, StatusPage::Migrations::Constants::REDIS_EXPIRY)
      expect(EmailNotification).to receive(:enable!).with(Account.current)
      subject.call
    end
  end
end
