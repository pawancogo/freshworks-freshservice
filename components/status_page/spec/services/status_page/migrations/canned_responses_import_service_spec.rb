# frozen_string_literal: true

require_relative '../../../spec_helper'
require_relative '../../../helpers/status_page/migrations/payloads_helper'

RSpec.describe StatusPage::Migrations::CannedResponsesImportService, type: :serviceobject do
  include StatusPage::Migrations::PayloadsHelper
  let(:fst_account_id) { Faker::Number.number(digits: 8).to_i }
  let(:canned_responses_import_json) { canned_responses_json }
  let(:redis_key) { format(Redis::RedisKeys::FRESHSTATUS_MIGRATION_SYNC, account_id: @account.id) }
  let(:id_mappings_redis_key) { format(Redis::RedisKeys::FRESHSTATUS_MIGRATION_CANNED_RESPONSES_ID_MAP, account_id: account.id) }
  let(:import_status) { BaseRedis.get_full_hash(redis_key) }

  describe '#call' do
    before do
      allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :canned_responses_mapping, default_value: {})
        .and_return({})
    end

    context 'when data is present' do
      before do
        allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :canned_responses, default_value: {})
          .and_return(canned_responses_import_json)
      end

      context 'when import is successful' do
        it 'creates canned responses' do
          canned_responses = canned_responses_import_json['canned_responses']
          expect { described_class.call(fst_account_id: fst_account_id, import_status: import_status) }.to change { Workspace.current.canned_responses.count }.by(canned_responses.size)
        end

        it 'maps id and write to S3' do
          write_service_instance = instance_double(StatusPage::Migrations::DataHandlers::WriteService)
          allow(StatusPage::Migrations::DataHandlers::WriteService).to receive(:new).and_return(write_service_instance)
          allow(write_service_instance).to receive(:call)

          described_class.call(fst_account_id: fst_account_id, import_status: import_status)
          canned_response_folder = Workspace.current.canned_response_folders.find_by(name: 'Status page')
          canned_responses = canned_response_folder.canned_responses
          mapping = canned_responses_import_json['canned_responses'].each_with_object({}) do |json, hash|
            canned_response = canned_responses.find_by(title: json['name'])
            hash[json['id'].to_s] = canned_response.id.to_s if canned_response
          end
          expect(BaseRedis.key_exists?(id_mappings_redis_key)).to be_falsey
          expect(write_service_instance).to have_received(:call).with(module_name: :canned_responses_mapping, data: mapping)
        end
      end

      context 'when one of the canned response is already imported' do
        let(:folder) { Workspace.current.canned_response_folders.create!(name: 'Status page') }
        let(:canned_response) { Workspace.current.canned_responses.create!(title: canned_responses_import_json['canned_responses'][0]['name'], content_html: Faker::Lorem.paragraph, folder: folder, helpdesk_accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] }) }

        before do
          canned_responses_import_json['canned_responses'] = canned_responses_import_json['canned_responses'][0..0]
          allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :canned_responses, default_value: {})
            .and_return(canned_responses_import_json)

        end

        context 'when mapping is present in s3' do
          before do
            allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :canned_responses_mapping, default_value: {})
            .and_return({ canned_responses_import_json['canned_responses'][0]['id'].to_s => canned_response.id })
          end

          it 'does not create the canned response' do
            expect { described_class.call(fst_account_id: fst_account_id, import_status: import_status) }.not_to change { Workspace.current.canned_responses.count }
          end

          it 'logs info' do
            expect(Rails.logger).to receive(:info).with("#{StatusPage::Migrations::Constants::LOG_INFO} #{described_class.name} - Started for FST account ID: #{fst_account_id}")
            expect(Rails.logger).to receive(:info).with("#{StatusPage::Migrations::Constants::LOG_INFO} #{described_class.name} - Total canned responses to import: #{canned_responses_import_json['canned_responses'].size}")
            expect(Rails.logger).to receive(:info).with("#{StatusPage::Migrations::Constants::LOG_INFO} #{described_class.name} - Canned response with ID: #{canned_responses_import_json['canned_responses'][0]['id']} already imported")
            expect(Rails.logger).to receive(:info).with("#{StatusPage::Migrations::Constants::LOG_INFO} #{described_class.name} - Completed for FST account ID: #{fst_account_id}")
            described_class.call(fst_account_id: fst_account_id, import_status: import_status)
          end
        end

        context 'when mapping is present in redis' do
          before do
            BaseRedis.save_full_hash_in_key(id_mappings_redis_key, { canned_responses_import_json['canned_responses'][0]['id'].to_s => canned_response.id })
          end

          it 'does not create the canned response' do
            expect { described_class.call(fst_account_id: fst_account_id, import_status: import_status) }.not_to change { Workspace.current.canned_responses.count }
          end
        end
      end

      context 'when folder is not present' do
        it 'creates a folder' do
          expect(Workspace.current.canned_response_folders.find_by(name: 'Status page')).to be_nil
          described_class.call(fst_account_id: fst_account_id, import_status: import_status)
          expect(Workspace.current.canned_response_folders.find_by(name: 'Status page')).to be_present
        end
      end

      context 'when folder is present' do
        before do
          Workspace.current.canned_response_folders.create!(name: 'Status page')
        end

        it 'does not create a folder' do
          expect { described_class.call(fst_account_id: fst_account_id, import_status: import_status) }.not_to change { Workspace.current.canned_response_folders.count }
        end
      end

      context 'when one of the canned response is invalid' do
        before do
          canned_responses_import_json['canned_responses'][0]['name'] = nil
          allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :canned_responses, default_value: {})
            .and_return(canned_responses_import_json)
        end

        it 'imports all other canned responses' do
          expect { described_class.call(fst_account_id: fst_account_id, import_status: import_status) }.to change { Workspace.current.canned_responses.count }.by(canned_responses_import_json['canned_responses'].size - 1)
        end

        it 'logs error for the invalid canned response' do
          expect(Rails.logger).to receive(:error).with("#{StatusPage::Migrations::Constants::LOG_ERROR} #{described_class.name} - Failed to import canned response ID: #{canned_responses_import_json['canned_responses'][0]['id']} with error: Validation failed: Title is too short (minimum is 3 characters)")
          described_class.call(fst_account_id: fst_account_id, import_status: import_status)
        end
      end

      context 'when a canned response with the same title is already present' do
        let(:folder) { Workspace.current.canned_response_folders.create!(name: 'Status page') }
        before do
          canned_responses_import_json['canned_responses'] = canned_responses_import_json['canned_responses'][0..0]
          Workspace.current.canned_responses.create!(title: canned_responses_import_json['canned_responses'][0]['name'], content_html: Faker::Lorem.paragraph, folder: folder, helpdesk_accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] })
          allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :canned_responses, default_value: {})
            .and_return(canned_responses_import_json)
        end

        it 'creates the canned response' do
          described_class.call(fst_account_id: fst_account_id, import_status: import_status)
          canned_response = folder.canned_responses.last
          expect(canned_response.title).to eq("#{canned_responses_import_json['canned_responses'][0]['name']} (1)")
        end

        context 'when retries are exhausted' do
          before do
            stub_const('StatusPage::Migrations::CannedResponsesImportService::MAX_RETRIES', 0)
          end

          it 'logs error' do
            expect(Rails.logger).to receive(:error).with("#{StatusPage::Migrations::Constants::LOG_ERROR} #{described_class.name} - Failed to import canned response ID: #{canned_responses_import_json['canned_responses'][0]['id']} with error: Validation failed: Name has already been taken")
            described_class.call(fst_account_id: fst_account_id, import_status: import_status)
          end
        end
      end

    end

    context 'when data is not present' do
      before do
        allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :canned_responses, default_value: {})
          .and_return({})
      end

      it 'does not create any canned responses' do
        expect { described_class.call(fst_account_id: fst_account_id, import_status: import_status) }.not_to change { Workspace.current.canned_responses.count }
      end
    end

    context 'when there is an exception' do
      before do
        allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :canned_responses, default_value: {})
          .and_raise(StatusPage::Exceptions::ImportException.new('Error'))
      end

      it 'logs error' do
        expect(Rails.logger).to receive(:error).with("#{StatusPage::Migrations::Constants::LOG_ERROR} #{described_class.name} - Failed to import canned responses with error: Error")
        described_class.call(fst_account_id: fst_account_id, import_status: import_status)
      end
    end
  end
end
