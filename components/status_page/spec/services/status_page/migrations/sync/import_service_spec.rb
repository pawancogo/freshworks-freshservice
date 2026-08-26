# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe StatusPage::Migrations::Sync::ImportService, type: :serviceobject do
  let(:fst_account_id) { Faker::Number.number(digits: 8).to_i }
  let(:workspace_id) { Workspace.primary_workspace.display_id }

  subject { described_class.new(fst_account_id: fst_account_id, workspace_id: workspace_id) }

  describe '#call' do
    context 'when workspace is not found' do
      let(:workspace_id) { Faker::Number.number(digits: 8).to_i }

      it 'raises exception' do
        expect { subject.call }.to raise_error(StatusPage::Exceptions::ImportException, "#{described_class.name} - Workspace not found")
      end
    end

    context 'when workspace is found' do
      it 'sets current workspace' do
        allow(StatusPage::Migrations::Sync::ConfigsImportService).to receive(:call)
        allow(StatusPage::Migrations::Sync::MaintenanceImportService).to receive(:call)
        allow(StatusPage::Migrations::Sync::TicketsImportService).to receive(:call)
        expect(Workspace.current).to eq(Workspace.primary_workspace)
        subject.call
      end

      it 'syncs data' do
        expect(StatusPage::Migrations::Sync::ConfigsImportService).to receive(:call).with(fst_account_id: fst_account_id)
        expect(StatusPage::Migrations::Sync::MaintenanceImportService).to receive(:call).with(fst_account_id: fst_account_id)
        expect(StatusPage::Migrations::Sync::TicketsImportService).to receive(:call).with(fst_account_id: fst_account_id)
        subject.call
      end
    end
  end
end
