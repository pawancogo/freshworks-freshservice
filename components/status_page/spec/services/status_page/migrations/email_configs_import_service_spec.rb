# frozen_string_literal: true

require_relative '../../../spec_helper'
require_relative '../../../helpers/status_page/migrations/payloads_helper'

RSpec.describe StatusPage::Migrations::EmailConfigsImportService, type: :serviceobject do
  include StatusPage::Migrations::PayloadsHelper
  include WorkspaceHelper
  include EmailConfigsHelper

  let(:fst_account_id) { Faker::Number.number(digits: 8).to_i }
  let(:email_configs_import_json) { email_configuration_json }
  let(:redis_key) { format(Redis::RedisKeys::FRESHSTATUS_MIGRATION_SYNC, account_id: @account.id) }
  let(:import_status) { BaseRedis.get_full_hash(redis_key) }

  describe '#call' do
    context 'with valid data' do
      before do
        allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService)
          .to receive(:call)
          .with(module_name: :email_configuration, default_value: {})
          .and_return(email_configs_import_json)
      end

      context 'when is_send_verify is true' do
        it 'creates email configs' do
          described_class.call(fst_account_id: fst_account_id, import_status: import_status)
          email_config = Workspace.current.all_email_configs.find_by(reply_email: email_configs_import_json['email_configuration']['send_email'])
          expect(email_config).to be_present
        end
      end

      context 'when email domain is same as account domain' do
        let(:send_email) { "#{Faker::Internet.user_name}@#{current_account.full_domain}" }

        before do
          email_configs_import_json['email_configuration']['send_email'] = send_email
          allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService)
            .to receive(:call)
            .with(module_name: :email_configuration, default_value: {})
            .and_return(email_configs_import_json)
        end

        it 'sets to_email as send_email' do
          described_class.call(fst_account_id: fst_account_id, import_status: import_status)
          email_config = Workspace.current.all_email_configs.find_by(reply_email: send_email)
          expect(email_config.to_email).to eq(send_email)
        end
      end

      context 'when is_send_verify is false' do
        before do
          email_configs_import_json['email_configuration']['is_send_verify'] = false
          allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService)
            .to receive(:call)
            .with(module_name: :email_configuration, default_value: {})
            .and_return(email_configs_import_json)
        end

        it 'does not create email configs' do
          expect { described_class.call(fst_account_id: fst_account_id, import_status: import_status) }.not_to change { Workspace.current.all_email_configs.count }
        end

        it 'logs that send email is verified' do
          expect(Rails.logger).to receive(:error).with("#{StatusPage::Migrations::Constants::LOG_ERROR} #{described_class.name} - Send email is not verified for FST account ID: #{fst_account_id}")
          described_class.call(fst_account_id: fst_account_id, import_status: import_status)
        end
      end

      context 'when send_email is not present' do
        before do
          email_configs_import_json['email_configuration']['send_email'] = nil
          allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService)
            .to receive(:call)
            .with(module_name: :email_configuration, default_value: {})
            .and_return(email_configs_import_json)
        end

        it 'does not create email configs' do
          expect { described_class.call(fst_account_id: fst_account_id, import_status: import_status) }.not_to change { Workspace.current.all_email_configs.count }
        end
      end

      context 'when email_config with send_email is already present' do
        context 'within same workspace' do
          before do
            create_email_config({ reply_email: email_configs_import_json['email_configuration']['send_email'] })
          end

          it 'does not create email configs' do
            expect { described_class.call(fst_account_id: fst_account_id, import_status: import_status) }.not_to change { Workspace.current.all_email_configs.count }
          end

          it 'logs error' do
            expect(Rails.logger).to receive(:error).with(/#{StatusPage::Migrations::Constants::LOG_ERROR} #{described_class.name} - Failed to import email configuration with error: Mysql2::Error: Duplicate entry/)
            described_class.call(fst_account_id: fst_account_id, import_status: import_status)
          end
        end

        context 'within different workspace' do
          let(:it_workspace) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:it]) }

          before do
            create_email_config({ reply_email: email_configs_import_json['email_configuration']['send_email'] })
            it_workspace.make_current
          end

          it 'does not create email configs' do
            expect { described_class.call(fst_account_id: fst_account_id, import_status: import_status) }.not_to change { it_workspace.email_configs.count }
          end

          it 'logs error' do
            expect(Rails.logger).to receive(:error).with(/#{StatusPage::Migrations::Constants::LOG_ERROR} #{described_class.name} - Failed to import email configuration with error: Mysql2::Error: Duplicate entry/)
            described_class.call(fst_account_id: fst_account_id, import_status: import_status)
          end
        end
      end
    end

    context 'with invalid data' do
      before do
        allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService)
          .to receive(:call)
          .with(module_name: :email_configuration, default_value: {})
          .and_return({})
      end

      it 'does not create email configs' do
        expect { described_class.call(fst_account_id: fst_account_id, import_status: import_status) }.not_to change { Workspace.current.all_email_configs.count }
      end
    end
  end
end
