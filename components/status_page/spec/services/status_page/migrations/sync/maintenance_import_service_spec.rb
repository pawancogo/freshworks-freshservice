# frozen_string_literal: true

require_relative '../../../../spec_helper'
require Rails.root.join('components/change/spec/helpers/change/change_window_test_helper.rb')
require_relative '../../../../helpers/status_page/migrations/payloads_helper'

RSpec.describe StatusPage::Migrations::Sync::MaintenanceImportService, type: :serviceobject do
  include Change::ChangeWindowsTestHelper
  include StatusPage::Migrations::PayloadsHelper

  let(:fst_account_id) { Faker::Number.number(digits: 8) }
  let!(:maintenance_windows) do
    Array.new(3) { create_change_window(workspace_id: Workspace.primary_workspace_display_id) }
  end
  let!(:maintenance_sp_mapping) do
    maintenance_windows.each_with_object({}) do |maintenance_window, mapping|
      mapping[maintenance_window.id.to_s] = Faker::Number.number(digits: 3).to_i
    end
  end
  let(:status_page_configs_import_json) { status_page_configs_json }

  before do
    allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :maintenance_sp_mapping, default_value: {}).and_return(maintenance_sp_mapping)
    allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :status_page_configs, default_value: {}).and_return(status_page_configs_import_json)
  end

  describe '#call' do
    context 'with valid mapping files' do
      it 'updates status page reference id' do
        described_class.call(fst_account_id: fst_account_id)
        maintenance_sp_mapping.each do |maintenance_window_id, ref_id|
          expect(Workspace.current.change_windows.find_by(id: maintenance_window_id.to_i).status_page_ref_id).to eq(ref_id)
        end
      end

      it 'creates module mappings for maintenance windows' do
        expect { described_class.call(fst_account_id: fst_account_id) }
          .to change { StatusPage::ModuleMapping.count }.by(maintenance_windows.size)
      end

      it 'creates module mappings with correct data' do
        described_class.call(fst_account_id: fst_account_id)

        maintenance_windows.each do |maintenance_window|
          mapping = maintenance_window.status_page_module_mappings.first
          expect(mapping).to be_present
          expect(mapping.status_page_id).to eq(status_page_configs_import_json['id'])
          expect(mapping.disruption_id).to eq(maintenance_sp_mapping[maintenance_window.id.to_s])
          expect(mapping.module_type).to eq('Itil::ChangeWindow')
        end
      end

      it 'also updates status_page_ref_id for backward compatibility' do
        described_class.call(fst_account_id: fst_account_id)

        maintenance_sp_mapping.each do |maintenance_window_id, ref_id|
          expect(Workspace.current.change_windows.find_by(id: maintenance_window_id.to_i).status_page_ref_id).to eq(ref_id)
        end
      end

      context 'when status_page_configs is missing from S3' do
        before do
          allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :status_page_configs, default_value: {}).and_return({})
        end

        it 'raises an exception' do
          expect { described_class.call(fst_account_id: fst_account_id) }
            .to raise_error(StatusPage::Exceptions::ImportException, "#{described_class.name} - Status page config not found in S3")
        end
      end
    end

    context 'when mapping file is not available' do
      it 'does not update status page reference id' do
        allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :maintenance_sp_mapping, default_value: {}).and_return({})
        described_class.call(fst_account_id: fst_account_id)
        maintenance_sp_mapping.each do |maintenance_window_id, _ref_id|
          expect(Workspace.current.change_windows.find_by(id: maintenance_window_id.to_i).status_page_ref_id).to be_nil
        end
      end
    end

    context 'when update fails' do
      it 'raises exception' do
        allow_any_instance_of(Itil::ChangeWindow).to receive(:update!).and_raise(ActiveRecord::RecordInvalid)
        expect { described_class.call(fst_account_id: fst_account_id) }.to raise_exception(ActiveRecord::RecordInvalid)
      end
    end
  end
end
