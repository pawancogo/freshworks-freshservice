# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe DevopsPlatform::Public::CredentialService, type: :service do

  include CredentialsHelper
  before(:each) do
    allow_any_instance_of(Account).to receive(:features_included?).and_call_original
    allow_any_instance_of(Account).to receive(:features_included?).with(:devops_platform).and_return(true)
  end

  describe '#call' do
    before(:each) do
      allow_any_instance_of(DevopsPlatform::CredentialSyncService).to receive(:call)
    end

    context 'when credential' do
      before do
        options = { credential_type: Itil::CredentialsConstants::INVERT_TYPES['Personal Access Token'], credential_data: { 'credentials' => { app_name: Itil::CredentialsConstants::DEVOPS_APP_NAME[0], 'personal_access_token' => SecureRandom.hex(16)} }}
        @credential = create_test_credentials(options)
        @app_name = @credential.credential_data.dig('credentials', 'app_name')
        allow(Account).to receive(:current).and_return(@account)
      end

      describe 'is updated' do
        it 'credential worker is not enqueued if any other field other than secret and app_name is updated' do
          Sidekiq::Testing.fake! do
            RequestStore.store[:credential_data] = @credential.credential_data_decrypted
            existing_jobs = DevopsPlatform::CredentialsWorker.jobs.count
            new_credential = @credential
            new_credential['name'] = Faker::Lorem.word
            @credential = new_credential
            @credential.save!
            expect(DevopsPlatform::CredentialsWorker.jobs.last).to eq(nil)
            expect(DevopsPlatform::CredentialsWorker.jobs.count).to eq(existing_jobs)
          end
        end
        it 'credential worker is not enqueued if the credential does not belong to DevOps application' do
          Sidekiq::Testing.fake! do
            existing_jobs = DevopsPlatform::CredentialsWorker.jobs.count
            options = { credential_type: Itil::CredentialsConstants::INVERT_TYPES['Personal Access Token'], credential_data: { 'credentials' => { app_name: Faker::Lorem.word, 'personal_access_token' => SecureRandom.hex(16)} }}
            credential = create_test_credentials(options)
            RequestStore.store[:credential_data] = credential.credential_data_decrypted
            new_credential = credential.credential_data
            new_credential['credentials']['personal_access_token'] = SecureRandom.hex(16)
            credential.credential_data = new_credential
            credential.save!
            expect(DevopsPlatform::CredentialsWorker.jobs.last).to eq(nil)
            expect(DevopsPlatform::CredentialsWorker.jobs.count).to eq(existing_jobs)
          end
        end
      end

      describe 'is deleted' do
        it 'credential worker is not enqueued if the credential does not belong to DevOps application' do
          Sidekiq::Testing.fake! do
            existing_jobs = DevopsPlatform::CredentialsWorker.jobs.count
            options = { credential_type: Itil::CredentialsConstants::INVERT_TYPES['Personal Access Token'], credential_data: { 'credentials' => { app_name: Faker::Lorem.word, 'personal_access_token' => SecureRandom.hex(16)} }}
            credential = create_test_credentials(options)
            RequestStore.store[:credential_data] = credential.credential_data_decrypted
            credential.destroy
            expect(DevopsPlatform::CredentialsWorker.jobs.last).to eq(nil)
            expect(DevopsPlatform::CredentialsWorker.jobs.count).to eq(existing_jobs)
          end
        end

      end
    end

    def sidekiq_args(app_name, action, credential)
      {
        app_name: app_name,
        credential_id: credential.id,
        version: credential.updated_at.to_i,
        action: action
      }
    end
  end
end
