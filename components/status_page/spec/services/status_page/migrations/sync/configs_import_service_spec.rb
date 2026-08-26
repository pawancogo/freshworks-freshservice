# frozen_string_literal: true

require_relative '../../../../spec_helper'
require_relative '../../../../helpers/status_page/migrations/payloads_helper'

RSpec.describe StatusPage::Migrations::Sync::ConfigsImportService, type: :serviceobject do
  include StatusPage::Migrations::PayloadsHelper

  let(:fst_account_id) { Faker::Number.number(digits: 8).to_i }
  let(:status_page_configs_import_json) { status_page_configs_json }

  subject { described_class.new(fst_account_id: fst_account_id) }

  describe '#call' do
    context 'when configs are not present' do
      before do
        allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :status_page_configs, default_value: {})
          .and_return({})
      end

      it 'raises exception' do
        expect { subject.call }.to raise_error(StatusPage::Exceptions::ImportException, "#{described_class.name} - Invalid status page configs data")
      end
    end

    context 'when configs are present' do
      before do
        allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :status_page_configs, default_value: {})
          .and_return(status_page_configs_import_json)
      end

      it 'imports status page configs' do
        subject.call

        expect(Config.status_page_config(Workspace.current)).to eq(
          account_id: status_page_configs_import_json['account_id'],
          status_pages: [
            {
              id: status_page_configs_import_json['id'],
              name: status_page_configs_import_json['name'],
              domain: status_page_configs_import_json['domain'],
              custom_domain: status_page_configs_import_json['custom_domain']
            }
          ]
        )
      end

      context 'when any config is missing' do
        before do
          status_page_configs_import_json.delete('id')
          allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :status_page_configs, default_value: {})
            .and_return(status_page_configs_import_json)
        end

        it 'raises exception' do
          expect { subject.call }.to raise_error(StatusPage::Exceptions::ImportException, "#{described_class.name} - Invalid status page configs data")
        end
      end

      context 'when no existing status page config' do
        it 'creates new config with the migrated status page' do
          subject.call

          expect(Config.status_page_config(Workspace.current)).to eq(
            account_id: status_page_configs_import_json['account_id'],
            status_pages: [
              {
                id: status_page_configs_import_json['id'],
                name: status_page_configs_import_json['name'],
                domain: status_page_configs_import_json['domain'],
                custom_domain: status_page_configs_import_json['custom_domain']
              }
            ]
          )
        end
      end

      context 'when existing status page config exists' do
        let(:existing_status_page) do
          {
            id: Faker::Number.number(digits: 5),
            name: 'Existing Status Page',
            domain: 'existing.status.example.com',
            custom_domain: nil
          }
        end

        before do
          Config.status_page = {
            account_id: Faker::Number.number(digits: 6),
            status_pages: [existing_status_page],
            workspace: Workspace.current
          }
        end

        it 'appends the migrated status page to existing config' do
          subject.call

          config = Config.status_page_config(Workspace.current)
          expect(config[:status_pages].size).to eq(2)
          expect(config[:status_pages].first).to eq(existing_status_page)
          expect(config[:status_pages].last).to eq(
            id: status_page_configs_import_json['id'],
            name: status_page_configs_import_json['name'],
            domain: status_page_configs_import_json['domain'],
            custom_domain: status_page_configs_import_json['custom_domain']
          )
        end

        it 'preserves the existing account_id' do
          existing_account_id = Config.status_page_config(Workspace.current)[:account_id]
          subject.call

          expect(Config.status_page_config(Workspace.current)[:account_id]).to eq(existing_account_id)
        end
      end

      context 'when same status page already exists' do
        let(:old_name) { 'Old Status Page Name' }
        let(:old_domain) { 'old.status.example.com' }

        before do
          Config.status_page = {
            account_id: status_page_configs_import_json['account_id'],
            status_pages: [
              {
                id: status_page_configs_import_json['id'],
                name: old_name,
                domain: old_domain,
                custom_domain: nil
              }
            ],
            workspace: Workspace.current
          }
        end

        it 'does not create duplicate status page' do
          subject.call

          config = Config.status_page_config(Workspace.current)
          expect(config[:status_pages].size).to eq(1)
        end

        it 'updates the existing status page with new values' do
          subject.call

          config = Config.status_page_config(Workspace.current)
          updated_status_page = config[:status_pages].first
          expect(updated_status_page[:name]).to eq(status_page_configs_import_json['name'])
          expect(updated_status_page[:domain]).to eq(status_page_configs_import_json['domain'])
          expect(updated_status_page[:custom_domain]).to eq(status_page_configs_import_json['custom_domain'])
        end
      end
    end
  end
end
