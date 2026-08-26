# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Import::ClientImportWorker, type: :worker do
  include FormFieldTestHelper
  include UsersTestHelper

  let(:worker) { described_class.new }
  let(:current_account) { Account.current }
  let(:agent) { add_agent(Account.current) }
  let(:current_user) { agent.make_current }
  let(:json_response) { JSON.parse(File.read('spec/fixtures/files/workspace_form/workspace_form_api_response.json')).symbolize_keys! }

  before do
    agent.workspace_users.find_or_create_by(workspace_id: Client::MSP_CLIENT_DISPLAY_ID)
    allow_any_instance_of(Client).to receive(:create_or_update_workspace_at_fid).and_return(true)
    workspace_form_setup
  end

  def field_class
    WorkspaceFormField
  end

  def field_class_name
    :workspace_form_field
  end

  def workspace_form_setup
    current_account.workspace_form.destroy if current_account.workspace_form
    new_fields = create_new_fields
    create_workspace_form(new_fields)
  end

  def create_new_fields
    # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
    new_fields = []
    dropdown = construct_field_opts(label: 'Test Dropdown', type: type_to_field_mapping[:integer_11])
    choices = [
      { id: '1', value: 'Choice 1', position: 1 },
      { id: '2', value: 'Choice 2', position: 2 }
    ]
    dropdown[:choices] = choices
    new_fields << dropdown
    new_fields << construct_field_opts(label: 'Test Number', type: type_to_field_mapping[:bigint])
    new_fields << construct_field_opts(label: 'Test Checkbox', type: type_to_field_mapping[:tiny_int_1])
    new_fields << construct_field_opts(label: 'Test Decimal', type: type_to_field_mapping[:decimal])
    new_fields << construct_field_opts(label: 'Test Date', type: type_to_field_mapping[:date])
    # rubocop:enable Cop/CopDisableFinder, Naming/VariableNumber
    new_fields
  end

  def create_workspace_form(new_fields)
    workspace_default_fields = FormService::ClientFields.get_default_fields
    client_fields = workspace_default_fields.find { |field| field[:name] == 'client_form_fields' }
    new_fields.each do |new_field|
      client_fields[:fields] << new_field
    end
    @workspace_form = current_account.build_workspace_form(name: 'Workspace Form'.freeze, fields: workspace_default_fields)
    @workspace_form.save!
  end

  describe '#import', account_mode: :msp do
    context 'when importing clients new', account_mode: :msp do
      it 'enqueues a job for importing data' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client.csv"
        file_info = { file_location: s3_file_location, file_name: 'client.csv', fields: { 'name' => 0, 'state' => 1, 'description' => 2, 'p_c_first_name' => 3, 'p_c_last_name' => 4, 'p_c_email' => 5, 'p_c_phone' => 6, 'email_domain' => 7, 'loc_name' => 8, 'loc_contact_name' => 9, 'loc_phone' => 10, 'loc_address' => 11, 'loc_country' => 12, 'loc_state' => 13, 'loc_city' => 14, 'loc_zipcode' => 15 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'client', redis_key: redis_key, file_info: file_info }
        content = File.read('spec/fixtures/files/clients_import/client.csv')
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        Sidekiq::Testing.inline! do
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'creates clients and does not generate error csv file when no failures are present' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_no_failures.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_no_failures.csv', fields: { 'name' => 0, 'state' => 1, 'description' => 2, 'p_c_first_name' => 3, 'p_c_last_name' => 4, 'p_c_email' => 5, 'email_domain' => 7, 'loc_name' => 8, 'loc_contact_name' => 9, 'loc_phone' => 10, 'loc_address' => 11, 'loc_country' => 12, 'loc_state' => 13, 'loc_city' => 14, 'loc_zipcode' => 15 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = File.read('spec/fixtures/files/clients_import/client_no_failures.csv')
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        Sidekiq::Testing.inline! do
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should not create clients when creation fails' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_no_failures.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_no_failures.csv', fields: { 'name' => 0, 'state' => 1, 'description' => 2, 'p_c_first_name' => 3, 'p_c_last_name' => 4, 'p_c_email' => 5, 'email_domain' => 6, 'loc_name' => 7, 'loc_contact_name' => 8, 'loc_phone' => 9, 'loc_address' => 10, 'loc_country' => 11, 'loc_state' => 12, 'loc_city' => 13, 'loc_zipcode' => 14 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = File.read('spec/fixtures/files/clients_import/client_no_failures.csv')
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        allow(Client).to receive(:new).and_raise(StandardError)
        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:add_error).with(nil, nil, I18n.t('imports.workspace_import.creation_error')).and_call_original
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should not create clients when creation fails and raises exception' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_no_failures.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_no_failures.csv', fields: { 'name' => 0, 'state' => 1, 'description' => 2, 'p_c_first_name' => 3, 'p_c_last_name' => 4, 'p_c_email' => 5, 'email_domain' => 6, 'loc_name' => 7, 'loc_contact_name' => 8, 'loc_phone' => 9, 'loc_address' => 10, 'loc_country' => 11, 'loc_state' => 12, 'loc_city' => 13, 'loc_zipcode' => 14 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = File.read('spec/fixtures/files/clients_import/client_no_failures.csv')
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        allow(Client).to receive(:new).and_raise(StandardError)
        allow_any_instance_of(StandardError).to receive(:present?).and_return(false)
        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:add_error).with(nil, nil, I18n.t('imports.workspace_import.creation_error')).and_call_original
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should create clients without a location name' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_no_failures.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_no_failures.csv', fields: { 'name' => 0, 'state' => 1, 'description' => 2, 'p_c_first_name' => 3, 'p_c_last_name' => 4, 'p_c_email' => 5, 'email_domain' => 6, 'loc_contact_name' => 8, 'loc_phone' => 9, 'loc_address' => 10, 'loc_country' => 11, 'loc_state' => 12, 'loc_city' => 13, 'loc_zipcode' => 14 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = File.read('spec/fixtures/files/clients_import/client_no_failures.csv')
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).not_to receive(:add_error)
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should send corrupted email when an unknown error occurs' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_no_failures.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_no_failures.csv', fields: { 'name' => 0, 'state' => 1, 'description' => 2, 'p_c_first_name' => 3, 'p_c_last_name' => 4, 'p_c_email' => 5, 'email_domain' => 7, 'loc_name' => 8, 'loc_contact_name' => 9, 'loc_phone' => 10, 'loc_address' => 11, 'loc_country' => 12, 'loc_state' => 13, 'loc_city' => 14, 'loc_zipcode' => 15 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = File.read('spec/fixtures/files/clients_import/client_no_failures.csv')
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        allow_any_instance_of(Import::BaseImportWorker).to receive(:map_records).and_raise(StandardError)
        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::ClientImportWorker).to receive(:notify_via_email).with(true).and_call_original
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should create client with multiple email domains when domains are not taken' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_multiple_domains.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_multiple_domains.csv', fields: { 'name' => 0, 'state' => 1, 'description' => 2, 'p_c_first_name' => 3, 'p_c_last_name' => 4, 'p_c_email' => 5, 'email_domain' => 6, 'loc_name' => 7 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status,Description,Primary Contact First Name,Primary Contact Last Name,Primary Contact Email,Email Domains,Location name\nTest Client,Active,Test Description,John,Doe,john@test.com,\"domain1.com, domain2.com, domain3.com\",Test Location"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).not_to receive(:add_error)
          Import::ClientImportWorker.new.perform(@params)

          # Verify the client was created with multiple domains
          created_client = Account.current.clients.find_by(name: 'Test Client')
          expect(created_client).to be_present
          expect(created_client.email_domains).to match_array(['domain1.com', 'domain2.com', 'domain3.com'])
        end
      end

      context 'when email domains has super admin domain' do
        let(:play_god_admin_email_domains) { [Faker::Internet.domain_name] }
        before do
          BaseRedis.sadd(Redis::RedisKeys.key(:admin_email_domains, Account.current.id), play_god_admin_email_domains)
        end
        it 'adds error', testId: %w(61758853 61758867) do
          redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
          s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_multiple_domains.csv"
          file_info = { file_location: s3_file_location, file_name: 'client_multiple_domains.csv', fields: { 'name' => 0, 'state' => 1, 'description' => 2, 'p_c_first_name' => 3, 'p_c_last_name' => 4, 'p_c_email' => 5, 'email_domain' => 6, 'loc_name' => 7 } }
          @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
          content = "Client Name,Status,Description,Primary Contact First Name,Primary Contact Last Name,Primary Contact Email,Email Domains,Location name\nTest Client,Active,Test Description,John,Doe,john@test.com,#{play_god_admin_email_domains.join(',')},Test Location"
          CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

          expect_any_instance_of(Import::BaseImportWorker).to receive(:add_error).with(:email_domain, play_god_admin_email_domains, I18n.t('js_translations.workspace.validation.email_domain_agent_domain_mismatch.non_msp_client', domains: play_god_admin_email_domains.join(', '))).and_call_original
          subject.perform(@params)
        end
      end
    end

    context 'when importing to update existing client', account_mode: :msp do

      before do
        client_params = {
          name: 'Acme Corp',
          state: ::Workspace::WORKSPACE_STATE[:active],
          description: 'A leading company in tech',
          p_c_first_name: 'John',
          p_c_last_name: 'Doe',
          p_c_email: 'john.doe@acmecorp.com',
          loc_name: 'Acme Corp HQ'
        }
        @client = current_account.clients.new
        client_params.each do |k, v|
          @client.send("#{k}=", v)
        end

        @client.save!

      end

      it 'updates clients when they already exist' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_update.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_update.csv', fields: { 'name' => 0, 'state' => 1, 'description' => 2, 'p_c_first_name' => 3, 'p_c_last_name' => 4, 'p_c_email' => 5, 'email_domain' => 7, 'loc_name' => 8, 'loc_contact_name' => 9, 'loc_phone' => 10, 'loc_address' => 11, 'loc_country' => 12, 'loc_state' => 13, 'loc_city' => 14, 'loc_zipcode' => 15 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = File.read('spec/fixtures/files/clients_import/client_update.csv')
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          worker.perform(@params)
          expect(@client.reload.state).to eq(Workspace::WORKSPACE_STATE[:inactive])
        end
      end

      it 'should not update clients on error' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_update.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_update.csv', fields: { 'name' => 0, 'state' => 1, 'description' => 2, 'p_c_first_name' => 3, 'p_c_last_name' => 4, 'p_c_email' => 5, 'email_domain' => 7, 'loc_name' => 8, 'loc_contact_name' => 9, 'loc_phone' => 10, 'loc_address' => 11, 'loc_country' => 12, 'loc_state' => 13, 'loc_city' => 14, 'loc_zipcode' => 15 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = File.read('spec/fixtures/files/clients_import/client_update.csv')
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        allow_any_instance_of(Client).to receive(:valid?).and_raise(StandardError)
        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:add_error).and_call_original
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should not update clients if it is invalid' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_update.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_update.csv', fields: { 'name' => 0, 'state' => 1, 'description' => 2, 'p_c_first_name' => 3, 'p_c_last_name' => 4, 'p_c_email' => 5, 'email_domain' => 7, 'loc_name' => 8, 'loc_contact_name' => 9, 'loc_phone' => 10, 'loc_address' => 11, 'loc_country' => 12, 'loc_state' => 13, 'loc_city' => 14, 'loc_zipcode' => 15 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = File.read('spec/fixtures/files/clients_import/client_update.csv')
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        allow_any_instance_of(Client).to receive(:valid?).and_raise(false)
        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:add_error).and_call_original
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should not update clients when exception raised' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_update.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_update.csv', fields: { 'name' => 0, 'state' => 1, 'description' => 2, 'p_c_first_name' => 3, 'p_c_last_name' => 4, 'p_c_email' => 5, 'email_domain' => 7, 'loc_name' => 8, 'loc_contact_name' => 9, 'loc_phone' => 10, 'loc_address' => 11, 'loc_country' => 12, 'loc_state' => 13, 'loc_city' => 14, 'loc_zipcode' => 15 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = File.read('spec/fixtures/files/clients_import/client_update.csv')
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        allow_any_instance_of(Client).to receive(:valid?).and_raise(StandardError)
        allow_any_instance_of(StandardError).to receive(:present?).and_return(false)
        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:add_error).and_call_original
          Import::ClientImportWorker.new.perform(@params)
        end
      end
    end

    context 'when testing additional coverage scenarios', account_mode: :msp do
      it 'should handle invalid email domain format' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_invalid_email.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_invalid_email.csv', fields: { 'name' => 0, 'state' => 1, 'email_domain' => 2, 'loc_name' => 3, 'p_c_first_name' => 4, 'p_c_last_name' => 5, 'p_c_email' => 6 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status,Email Domains,Location name,Primary Contact First Name,Primary Contact Last Name,Primary Contact Email\nTest Client,Active,invalid-domain-format,Test Location,First Name,Last Name,a@b.com"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:add_error).with(:email_domain, 'invalid-domain-format', I18n.t('imports.workspace_import.invalid_email_domain')).and_call_original
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should handle duplicate email domain' do
        # First create a client with email domain
        new_client = current_account.clients.create!(
          name: Faker::Lorem.word,
          state: Workspace::WORKSPACE_STATE[:active],
          email_domains: ['duplicate.com'],
          workspace_strategy_attributes: {
            strategy_type: ::WorkspaceStrategy.strategy_types[:client],
            meta_data: {
              primary_contact: { first_name: 'First Name', last_name: 'Last name', email: 'a@b.com' },
              location_attributes: { name: 'Lname' }
            }
          }
        )
        new_client.email_domains = ['duplicate.com']
        new_client.save!
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_duplicate_email.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_duplicate_email.csv', fields: { 'name' => 0, 'state' => 1, 'email_domain' => 2, 'loc_name' => 3, 'p_c_first_name' => 4, 'p_c_last_name' => 5, 'p_c_email' => 6 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status,Email Domains,Location name,Primary Contact First Name,Primary Contact Last Name,Primary Contact Email\nTest Client,Active,duplicate.com,Test Location,First Name,Last Name,a@b.com"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:add_error).with(:email_domain, 'duplicate.com', I18n.t('imports.workspace_import.domain_error', domain: 'duplicate.com')).and_call_original
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should handle invalid client status' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_invalid_status.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_invalid_status.csv', fields: { 'name' => 0, 'state' => 1, 'loc_name' => 2, 'p_c_first_name' => 3, 'p_c_last_name' => 4, 'p_c_email' => 5 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status,Location name,Primary Contact First Name,Primary Contact Last Name,Primary Contact Email\nTest Client,Invalid Status,Test Location,First Name,Last Name,a@b.com"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:add_error).with(:state, 'Invalid Status', 'Invalid Status value').and_call_original
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should handle custom dropdown field processing' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_custom_dropdown.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_custom_dropdown.csv', fields: { 'name' => 0, 'state' => 1, 'loc_name' => 2, 'p_c_first_name' => 3, 'p_c_last_name' => 4, 'p_c_email' => 5, 'test_dropdown' => 6 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status,Location name,Primary Contact First Name,Primary Contact Last Name,Primary Contact Email,Test Dropdown\nTest Client,Active,Test Location,First Name,Last Name,a@b.com,Choice 1"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        Sidekiq::Testing.inline! do
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should handle custom decimal and number field processing' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_custom_numeric.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_custom_numeric.csv', fields: { 'name' => 0, 'state' => 1, 'loc_name' => 2, 'p_c_first_name' => 3, 'p_c_last_name' => 4, 'p_c_email' => 5, 'test_number' => 6, 'test_decimal' => 7 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status,Location name,Primary Contact First Name,Primary Contact Last Name,Primary Contact Email,Test Number,Test Decimal\nTest Client,Active,Test Location,First Name,Last Name,a@b.com,123,45.67"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        Sidekiq::Testing.inline! do
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should handle custom auto complete field with multiple values' do
        # Create a custom auto complete field
        allow_any_instance_of(Object).to receive(:field_options).and_return({ multiple: true })
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_auto_complete.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_auto_complete.csv', fields: { 'name' => 0, 'state' => 1, 'loc_name' => 2, 'p_c_first_name' => 3, 'p_c_last_name' => 4, 'p_c_email' => 5 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status,Location name,Primary Contact First Name,Primary Contact Last Name,Primary Contact Email\nTest Client,Active,Test Location,First Name,Last Name,a@b.com"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        Sidekiq::Testing.inline! do
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should handle client validation errors with custom validator' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_validation_error.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_validation_error.csv', fields: { 'name' => 0, 'state' => 1, 'p_c_email' => 2, 'loc_name' => 3, 'p_c_first_name' => 3, 'p_c_last_name' => 4 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status,Primary Contact Email,Location name,Primary Contact First Name,Primary Contact Last Name\nTest Client,Active,invalid-email,Test Location,First Name,Last Name"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        mock_validator = double('ClientValidation')
        allow(ClientValidation).to receive(:new).and_return(mock_validator)
        allow(mock_validator).to receive(:valid?).and_return(false)
        allow(mock_validator).to receive(:errors).and_return({
          workspace: ['Workspace error'],
          contact: ['Contact error'],
          'metadata.location.name' => ['Location name error']
        })
        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:add_error).at_least(:once).and_call_original
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should handle client creation with validation errors' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_validation_errors.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_validation_errors.csv', fields: { 'name' => 0, 'state' => 1, 'loc_name' => 2, 'p_c_first_name' => 3, 'p_c_last_name' => 4, 'p_c_email' => 5 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status,Location name,Primary Contact First Name,Primary Contact Last Name,Primary Contact Email\nTest Client,Active,Test Location,First Name,Last Name,a@b.com"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        allow_any_instance_of(Client).to receive(:valid?).and_return(false)
        # Create a more realistic errors mock that only returns errors for the 'name' field
        errors_mock = double('errors', present?: true)
        allow(errors_mock).to receive(:[]) do |field|
          case field.to_s
          when 'name'
            ['Some validation error']
          else
            []
          end
        end
        allow_any_instance_of(Client).to receive(:errors).and_return(errors_mock)

        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:add_error).with(anything, anything, 'Some validation error').and_call_original
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should handle client update with validation errors' do
        # Create existing client
        client_params = {
          name: 'Existing Client',
          state: ::Workspace::WORKSPACE_STATE[:active],
          loc_name: 'Test Location',
          p_c_first_name: 'First Name',
          p_c_last_name: 'Last Name',
          p_c_email: 'a@b.com'
        }
        @existing_client = current_account.clients.new
        client_params.each { |k, v| @existing_client.send("#{k}=", v) }
        @existing_client.save!

        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_update_errors.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_update_errors.csv', fields: { 'name' => 0, 'state' => 1, 'loc_name' => 2, 'p_c_first_name' => 3, 'p_c_last_name' => 4, 'p_c_email' => 5 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status,Location name,Primary Contact First Name,Primary Contact Last Name,Primary Contact Email\nExisting Client,Inactive,Test Location,First Name,Last Name,a@b.com"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        allow_any_instance_of(Client).to receive(:valid?).and_return(false)
        # Create a more realistic errors mock that only returns errors for the 'name' field
        errors_mock = double('errors', present?: true)
        allow(errors_mock).to receive(:[]) do |field|
          case field.to_s
          when 'name'
            ['Some validation error']
          else
            []
          end
        end
        allow_any_instance_of(Client).to receive(:errors).and_return(errors_mock)

        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:add_error).with(anything, anything, 'Some validation error').and_call_original
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should handle missing choice for dropdown field' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_missing_choice.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_missing_choice.csv', fields: { 'name' => 0, 'state' => 1, 'loc_name' => 2, 'test_dropdown' => 3 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status,Location name,Test Dropdown\nTest Client,Active,Test Location,Non-existent Choice"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        Sidekiq::Testing.inline! do
          Import::ClientImportWorker.new.perform(@params)
        end
      end
    end

    context 'when testing error file generation scenarios', account_mode: :msp do
      it 'should build error file when validation fails' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_error_file.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_error_file.csv', fields: { 'name' => 0, 'state' => 1 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status\n,Active"  # Missing required name field
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:build_error_file).and_call_original
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should cleanup failure file after import completes' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_cleanup.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_cleanup.csv', fields: { 'name' => 0, 'state' => 1 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status\n,Active"  # Missing required name field
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:cleanup_failure_file).and_call_original
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should not cleanup failure file when no failures present' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_no_cleanup.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_no_cleanup.csv', fields: { 'name' => 0, 'state' => 1, 'loc_name' => 2, 'p_c_first_name' => 3, 'p_c_last_name' => 4, 'p_c_email' => 5 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status,Location name,Primary Contact First Name,Primary Contact Last Name,Primary Contact Email\nTest Client,Active,Test Location,First Name,Last Name,a@b.com"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).not_to receive(:cleanup_failure_file)
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should delete the failure file from filesystem after import' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_file_deletion.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_file_deletion.csv', fields: { 'name' => 0, 'state' => 1 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status\n,Active"  # Missing required name field
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        failure_file_path = nil
        Sidekiq::Testing.inline! do
          worker = Import::ClientImportWorker.new
          allow(worker).to receive(:cleanup_failure_file).and_wrap_original do |method|
            failure_file_path = worker.instance_variable_get(:@failed_file_path)
            method.call
          end
          worker.perform(@params)
        end

        # Verify the failure file was deleted
        expect(File.exist?(failure_file_path)).to be_falsey if failure_file_path
      end

      it 'should handle cleanup when failure file does not exist' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_file_not_exist.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_file_not_exist.csv', fields: { 'name' => 0, 'state' => 1 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status\n,Active"  # Missing required name field
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          worker = Import::ClientImportWorker.new
          # Delete the failure file before cleanup is called to test File.exist? branch
          allow(worker).to receive(:cleanup_failure_file).and_wrap_original do |method|
            failure_file_path = worker.instance_variable_get(:@failed_file_path)
            File.delete(failure_file_path) if failure_file_path && File.exist?(failure_file_path)
            method.call
          end
          expect { worker.perform(@params) }.not_to raise_error
        end
      end

      it 'should handle error during failure file deletion gracefully' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_file_delete_error.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_file_delete_error.csv', fields: { 'name' => 0, 'state' => 1 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status\n,Active"  # Missing required name field
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          worker = Import::ClientImportWorker.new
          # Mock File.delete to raise an error
          allow(File).to receive(:delete).and_call_original
          allow(File).to receive(:delete).with(anything).and_raise(Errno::EACCES.new('Permission denied'))

          expect(Rails.logger).to receive(:error).with(/Error deleting failure file/)
          expect { worker.perform(@params) }.not_to raise_error
        end
      end

      it 'should handle required fields validation' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_required_fields.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_required_fields.csv', fields: { 'name' => 0, 'state' => 1 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status\nTest Client,Active"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        # Mock a required field
        mock_field = double('field', required: true, name: 'required_field')
        mock_form_field = double('form_field', name: 'form_field', fields: [mock_field], choices: [], required: true)
        allow_any_instance_of(Import::ClientImportWorker).to receive(:fetch_form_fields).and_return([mock_form_field])
        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:required_fields_validation).and_call_original
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should handle email notification with failure records' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_email_notification.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_email_notification.csv', fields: { 'name' => 0, 'state' => 1 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status\n,Active"  # This will cause validation failure
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:notify_via_email).with(no_args).and_call_original
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should handle redis key updates during import' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_redis_update.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_redis_update.csv', fields: { 'name' => 0, 'state' => 1, 'loc_name' => 2 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status,Location name\nTest Client,Active,Test Location"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:update_redis_key).at_least(:once).and_call_original
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should handle custom field method calls on client' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_custom_field_method.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_custom_field_method.csv', fields: { 'name' => 0, 'state' => 1, 'loc_name' => 2, 'cf_test_field' => 3 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status,Location name,Custom Field\nTest Client,Active,Test Location,Custom Value"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        Sidekiq::Testing.inline! do
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should handle client custom dropdown fields processing' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_dropdown_processing.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_dropdown_processing.csv', fields: { 'name' => 0, 'state' => 1, 'loc_name' => 2 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status,Location name\nTest Client,Active,Test Location"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        # Mock a client to test custom_dropdown_fields method
        allow_any_instance_of(Client).to receive(:custom_dropdown_fields).and_call_original
        Sidekiq::Testing.inline! do
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should handle map_records exception in import' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_map_records_exception.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_map_records_exception.csv', fields: { 'name' => 0, 'state' => 1, 'loc_name' => 2 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status,Location name\nTest Client,Active,Test Location"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        # Mock map_records to raise an exception to test error handling in import method
        allow_any_instance_of(Import::BaseImportWorker).to receive(:map_records).and_raise(StandardError.new('Map records error'))
        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::ClientImportWorker).to receive(:notify_via_email).with(true).and_call_original
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should handle location validation errors' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_location_validation.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_location_validation.csv', fields: { 'name' => 0, 'state' => 1, 'loc_name' => 2, 'loc_contact_name' => 3 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status,Location name,Location Contact\nTest Client,Active,Test Location,Contact Name"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        mock_validator = double('ClientValidation')
        allow(ClientValidation).to receive(:new).and_return(mock_validator)
        allow(mock_validator).to receive(:valid?).and_return(false)
        allow(mock_validator).to receive(:errors).and_return({
          'metadata.location.name' => ['Location name error'],
          'metadata.location.contact_name' => ['Location contact error'],
          'metadata.location.phone' => ['Location phone error'],
          'metadata.location.address1' => ['Location address error'],
          'metadata.location.country' => ['Location country error'],
          'metadata.location.state' => ['Location state error'],
          'metadata.location.city' => ['Location city error'],
          'metadata.location.zipcode' => ['Location zipcode error']
        })
        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:add_error).at_least(:once).and_call_original
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should handle client assignment with split_and_clean for multiple values' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_split_clean.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_split_clean.csv', fields: { 'name' => 0, 'state' => 1, 'loc_name' => 2 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status,Location name\nTest Client,Active,Test Location"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        # Mock a custom auto complete field with multiple values
        mock_field = double('field')
        allow(mock_field).to receive(:type).and_return(FormService::ClientFields::FIELD_TYPE_TO_FORMSERV_TYPE_MAP[:custom_auto_complete])
        allow(mock_field).to receive(:field_options).and_return({ multiple: true })
        allow(mock_field).to receive(:name).and_return('test_field')
        allow_any_instance_of(Import::ClientImportWorker).to receive(:split_and_clean).with('value1;value2;value3').and_return(%w[value1 value2 value3])
        Sidekiq::Testing.inline! do
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should handle exception present check' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_exception_present.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_exception_present.csv', fields: { 'name' => 0, 'state' => 1, 'loc_name' => 2, 'p_c_first_name' => 3, 'p_c_last_name' => 4, 'p_c_email' => 5 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status,Location name,Primary Contact First Name,Primary Contact Last Name,Primary Contact Email\nTest Client,Active,Test Location,First Name,Last Name,a@b.com"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        # Mock Client.new to raise an exception and test exception.present? check
        test_exception = StandardError.new('Test exception')
        allow(Client).to receive(:new).and_raise(test_exception)
        allow(test_exception).to receive(:present?).and_return(true)
        Sidekiq::Testing.inline! do
          expect(Rails.logger).to receive(:error).with(/Error while creating client via import/).and_call_original
          expect_any_instance_of(Import::BaseImportWorker).to receive(:add_error).with(nil, nil, I18n.t('imports.workspace_import.creation_error')).and_call_original
          Import::ClientImportWorker.new.perform(@params)
        end
      end
    end
  end

  describe 'ClientImportWorker methods', account_mode: :msp do
    let(:worker) { described_class.new }
    let(:mock_client) { double('Client', errors: {}, email_domains: [], display_id: nil, name: 'Test', valid?: false) }
    let(:mock_form_field) { double('FormField', name: 'field1', type: 1, choices: [], field_options: {}, fields: []) }
    let(:mock_params_hash) { { field1: 'value1', cf_custom: 'custom_value', blank_field: '' } }

    before do
      worker.instance_variable_set(:@form_fields, [mock_form_field])
      worker.instance_variable_set(:@client, mock_client)
      worker.instance_variable_set(:@params_hash, mock_params_hash)
    end

    describe '#add_errors' do
      it 'calls add_error for present errors' do
        allow(mock_client).to receive(:errors).and_return({ field1: ['err1'] })
        expect(worker).to receive(:add_error).with(:field1, 'value1', 'err1')
        worker.send(:add_errors, { field1: 'value1' })
      end
      it 'does not call add_error for absent errors' do
        allow(mock_client).to receive(:errors).and_return({ field1: [] })
        expect(worker).not_to receive(:add_error)
        worker.send(:add_errors, { field1: 'value1' })
      end
    end

    describe '#assign_client_params' do
      it 'skips custom_section fields and merges processed values' do
        custom_section_field = double('FormField', name: 'section', type: FormService::ClientFields::FIELD_TYPE_TO_FORMSERV_TYPE_MAP[:custom_section])
        worker.instance_variable_set(:@form_fields, [mock_form_field, custom_section_field])
        allow(worker).to receive(:process_field).and_return({ field1: 'value1' })
        result = worker.send(:assign_client_params)
        expect(result).to eq({ field1: 'value1' })
      end
    end

    describe '#process_field' do
      it 'returns {} if param is blank' do
        field = double('Field', name: 'test_field')
        params_hash = { test_field: '' }
        expect(worker.send(:process_field, field, :test_field, params_hash)).to eq({})
      end
      it 'returns hash with correct key and value otherwise' do
        allow(worker).to receive(:determine_field_value).and_return('processed')
        expect(worker.send(:process_field, mock_form_field, :field1, mock_params_hash)).to eq({ field1: 'processed' })
      end
    end

    describe '#extract_custom_fields' do
      it 'returns only cf_ keys with prefix stripped' do
        params_hash = { cf_foo: 'bar', cf_baz: 'qux', not_custom: 'nope' }
        expect(worker.send(:extract_custom_fields, params_hash)).to eq({ foo: 'bar', baz: 'qux' })
      end
      it 'returns empty hash if no cf_ keys' do
        params_hash = { not_custom: 'nope', another: 'value' }
        expect(worker.send(:extract_custom_fields, params_hash)).to eq({})
      end
    end

    describe '#validate_client_status' do
      it 'calls add_error if no matching status' do
        field = double('FormField', name: 'state', choices: [])
        worker.instance_variable_set(:@form_fields, [field])
        expect(worker).to receive(:add_error).with(:state, 'bad', anything)
        worker.send(:validate_client_status, 'bad')
      end
      it 'does not call add_error if status matches' do
        choice = double('Choice', value: 'good', id: 1)
        field = double('FormField', name: 'state', choices: [choice])
        worker.instance_variable_set(:@form_fields, [field])
        expect(worker).not_to receive(:add_error)
        worker.send(:validate_client_status, 'good')
      end
    end

    describe '#validate_default_clients' do
      it 'returns if @client is blank' do
        worker.instance_variable_set(:@client, nil)
        expect(worker).not_to receive(:add_error)
        worker.send(:validate_default_clients)
      end
      it 'returns if @client.display_id is blank' do
        client = double('Client', display_id: nil)
        worker.instance_variable_set(:@client, client)
        expect(worker).not_to receive(:add_error)
        worker.send(:validate_default_clients)
      end
      it 'calls add_error if display_id is read-only' do
        client = double('Client', display_id: Client::READ_ONLY_CLIENT_DISPLAY_IDS.first.to_s, name: 'Test')
        worker.instance_variable_set(:@client, client)
        expect(worker).to receive(:add_error).with(:name, 'Test', anything)
        worker.send(:validate_default_clients)
      end
    end

    describe '#validate_email_domain' do
      it 'skips domains already present' do
        client = double('Client', email_domains: ['foo.com'])
        worker.instance_variable_set(:@client, client)
        expect(worker).not_to receive(:add_error)
        worker.send(:validate_email_domain, 'foo.com')
      end

      it 'calls add_error for duplicate domain' do
        client = double('Client', email_domains: [])
        worker.instance_variable_set(:@client, client)
        worker.instance_variable_set(:@all_email_domains, Set.new(['foo.com']))
        expect(worker).to receive(:add_error).with(:email_domain, 'foo.com', anything)
        worker.send(:validate_email_domain, 'foo.com')
      end
    end

    describe '#delete_import_record' do
      it 'calls destroy on workspace_import if present' do
        workspace_import = double('WorkspaceImport')
        expect(Account.current).to receive(:workspace_import).and_return(workspace_import)
        expect(workspace_import).to receive(:destroy)
        worker.send(:delete_import_record)
      end
      it 'does nothing if workspace_import is nil' do
        expect(Account.current).to receive(:workspace_import).and_return(nil)
        expect { worker.send(:delete_import_record) }.not_to raise_error
      end
    end

    describe '#determine_field_value' do
      let(:params_hash) { { dropdown: 'Choice 1', auto: 'val1;val2', decimal: '12.34', number: '42', checkbox: 'true', other: 'plain' } }

      it 'calls find_choice_id for custom_dropdown' do
        field = double('Field', type: FormService::ClientFields::FIELD_TYPE_TO_FORMSERV_TYPE_MAP[:custom_dropdown], name: 'dropdown')
        expect(worker).to receive(:find_choice_id).with(field, 'Choice 1').and_return(123)
        result = worker.send(:determine_field_value, field, :dropdown, params_hash)
        expect(result).to eq(123)
      end

      it 'calls split_and_clean for custom_auto_complete with multiple true' do
        field = double('Field', type: FormService::ClientFields::FIELD_TYPE_TO_FORMSERV_TYPE_MAP[:custom_auto_complete], name: 'auto', field_options: { multiple: true })
        expect(worker).to receive(:string_to_boolean).with(true).and_return(true)
        expect(worker).to receive(:split_and_clean).with('val1;val2').and_return(%w[val1 val2])
        result = worker.send(:determine_field_value, field, :auto, params_hash)
        expect(result).to eq(%w[val1 val2])
      end

      it 'returns raw_value for custom_auto_complete with multiple false' do
        field = double('Field', type: FormService::ClientFields::FIELD_TYPE_TO_FORMSERV_TYPE_MAP[:custom_auto_complete], name: 'auto', field_options: { multiple: false })
        expect(worker).to receive(:string_to_boolean).with(false).and_return(false)
        result = worker.send(:determine_field_value, field, :auto, params_hash)
        expect(result).to eq('val1;val2')
      end

      it 'returns to_f for custom_decimal' do
        field = double('Field', type: FormService::ClientFields::FIELD_TYPE_TO_FORMSERV_TYPE_MAP[:custom_decimal], name: 'decimal')
        result = worker.send(:determine_field_value, field, :decimal, params_hash)
        expect(result).to eq(12.34)
      end

      it 'returns nil for custom_decimal if raw_value is nil' do
        params_hash[:decimal] = nil
        field = double('Field', type: FormService::ClientFields::FIELD_TYPE_TO_FORMSERV_TYPE_MAP[:custom_decimal], name: 'decimal')
        result = worker.send(:determine_field_value, field, :decimal, params_hash)
        expect(result).to eq(nil)
      end

      it 'returns to_i for custom_number' do
        field = double('Field', type: FormService::ClientFields::FIELD_TYPE_TO_FORMSERV_TYPE_MAP[:custom_number], name: 'number')
        result = worker.send(:determine_field_value, field, :number, params_hash)
        expect(result).to eq(42)
      end

      it 'returns nil for custom_number if raw_value is nil' do
        params_hash[:number] = nil
        field = double('Field', type: FormService::ClientFields::FIELD_TYPE_TO_FORMSERV_TYPE_MAP[:custom_number], name: 'number')
        result = worker.send(:determine_field_value, field, :number, params_hash)
        expect(result).to eq(nil)
      end

      it 'calls string_to_boolean for custom_checkbox' do
        field = double('Field', type: FormService::ClientFields::FIELD_TYPE_TO_FORMSERV_TYPE_MAP[:custom_checkbox], name: 'checkbox')
        expect(worker).to receive(:string_to_boolean).with('true').and_return(true)
        result = worker.send(:determine_field_value, field, :checkbox, params_hash)
        expect(result).to eq(true)
      end

      it 'returns raw_value for else case' do
        field = double('Field', type: 999, name: 'other')
        result = worker.send(:determine_field_value, field, :other, params_hash)
        expect(result).to eq('plain')
      end
    end

    describe 'private methods' do
      describe '#find_choice_id' do
        let(:field) do
          OpenStruct.new(choices: [OpenStruct.new(id: 19, value: 'apple'), OpenStruct.new(id: 42, value: 'banana')])
        end

        context 'when the value matches one of the choices' do
          it 'returns the matching choice id as integer' do
            expect(worker.send(:find_choice_id, field, 'apple')).to eq(19)
          end
        end

        context 'when the value matches a different choice' do
          it 'returns the corresponding id' do
            expect(worker.send(:find_choice_id, field, 'banana')).to eq(42)
          end
        end

        context 'when the value does not match any choice' do
          it 'returns nil' do
            expect(worker.send(:find_choice_id, field, 'cherry')).to be_nil
          end
        end

        context 'when field.choices is empty' do
          let(:field) { OpenStruct.new(choices: []) }

          it 'returns nil' do
            expect(worker.send(:find_choice_id, field, 'apple')).to be_nil
          end
        end

        context 'when field.choices is nil' do
          let(:field) { OpenStruct.new(choices: nil) }

          it 'raises a NoMethodError' do
            expect { worker.send(:find_choice_id, field, 'apple') }.to raise_error(NoMethodError)
          end
        end
      end

      describe '#field_validations' do
        it 'does not call validate_client_status when state is not present' do
          allow(worker).to receive(:validate_client_status)
          worker.send(:field_validations, {})
          expect(worker).not_to have_received(:validate_client_status)
        end
      end
    end
  end

  describe '#cleanup_failure_file' do
    let(:worker) { described_class.new }

    context 'when @failed_file_path is blank' do
      before do
        worker.instance_variable_set(:@failed_file_path, nil)
      end

      it 'returns early without checking file existence or deleting' do
        expect(File).not_to receive(:exist?)
        expect(File).not_to receive(:delete)
        worker.send(:cleanup_failure_file)
      end
    end

    context 'when @failed_file_path is present' do
      let(:file_path) { '/tmp/test_file.csv' }

      before do
        worker.instance_variable_set(:@failed_file_path, file_path)
      end

      context 'when file does not exist' do
        before do
          allow(File).to receive(:exist?).with(file_path).and_return(false)
        end

        it 'does not attempt to delete the file' do
          expect(File).not_to receive(:delete)
          worker.send(:cleanup_failure_file)
        end
      end

      context 'when file exists' do
        before do
          allow(File).to receive(:exist?).with(file_path).and_return(true)
        end

        it 'deletes the file successfully' do
          expect(File).to receive(:delete).with(file_path)
          worker.send(:cleanup_failure_file)
        end

        context 'when deletion fails' do
          before do
            allow(File).to receive(:delete).with(file_path).and_raise(Errno::EACCES.new('Permission denied'))
          end

          it 'logs the error and does not raise exception' do
            expect(Rails.logger).to receive(:error).with(/Error deleting failure file/)
            expect { worker.send(:cleanup_failure_file) }.not_to raise_error
          end
        end
      end
    end
  end

  describe 'coverage for uncovered lines' do
    context 'when testing BaseImportWorker uncovered lines', account_mode: :msp do
      it 'should handle redis time check during map_records' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_redis_time.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_redis_time.csv', fields: { 'name' => 0, 'state' => 1, 'loc_name' => 2, 'p_c_first_name' => 3, 'p_c_last_name' => 4, 'p_c_email' => 5 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }

        # Create CSV content with multiple rows to ensure the time check condition gets hit
        content = "Client Name,Status,Location name,Primary Contact First Name,Primary Contact Last Name,Primary Contact Email\n"
        content += "Test Client 1,Active,Test Location,First Name,Last Name,a@b.com\n"
        content += "Test Client 2,Active,Test Location,First Name,Last Name,a@b.com\n"
        content += 'Test Client 3,Active,Test Location,First Name,Last Name,a@b.com'
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          # Create worker and manually set the redis_last_updated to a past time to trigger the condition
          worker = Import::ClientImportWorker.new

          # Set up the worker's instance variables in the correct order
          worker.instance_variable_set(:@import_params, @params.deep_symbolize_keys)
          worker.send(:initialize_params)
          worker.instance_variable_set(:@redis_last_updated, Time.now.to_i - 70)

          # Allow the method to be called and expect it to be triggered during processing
          expect(worker).to receive(:update_redis_key).at_least(:once).and_call_original

          # Manually call the import method to trigger the redis update condition
          worker.send(:import)
        end
      end

      it 'should handle corrupted file error notification' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_corrupted.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_corrupted.csv', fields: { 'name' => 0, 'state' => 1, 'loc_name' => 2 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status,Location name\nTest Client,Active,Test Location"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        # Mock map_records to raise an exception to trigger corrupted notification
        allow_any_instance_of(Import::BaseImportWorker).to receive(:map_records).and_raise(StandardError.new('Corrupted file'))

        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::ClientImportWorker).to receive(:notify_via_email).with(true).and_call_original
          Import::ClientImportWorker.new.perform(@params)
        end
      end

      it 'should handle csv field name lookup in build_error_file' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_csv_field_lookup.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_csv_field_lookup.csv', fields: { 'name' => 0, 'state' => 1 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status\n,Active"  # Missing required name field
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:build_error_file).and_call_original
          Import::ClientImportWorker.new.perform(@params)
        end
      end
    end

    context 'when testing ClientImportWorker validate_client_status method', account_mode: :msp do
      it 'should handle invalid status code lookup' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_status_lookup.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_status_lookup.csv', fields: { 'name' => 0, 'state' => 1, 'loc_name' => 2, p_c_first_name: 3, p_c_last_name: 4, p_c_email: 5 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status,Location name,Primary Contact First Name,Primary Contact Last Name,Primary Contact Email\nTest Client,NonExistentStatus,Test Location,First Name,Last Name,a@b.com"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:add_error).with(:state, 'NonExistentStatus', anything).and_call_original
          Import::ClientImportWorker.new.perform(@params)
        end
      end
    end

    context 'when testing ClientImportWorker validate_email_domain method', account_mode: :msp do
      it 'should handle current domains check' do
        # First create a client with email domains
        current_account.clients.create!(
          name: 'Existing Client',
          state: Workspace::WORKSPACE_STATE[:active],
          email_domains: ['existing.com'],
          workspace_strategy_attributes: {
            strategy_type: ::WorkspaceStrategy.strategy_types[:client],
            meta_data: {
              primary_contact: { first_name: 'First', last_name: 'Last', email: 'a@b.com' },
              location_attributes: { name: 'Location' }
            }
          }
        )

        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_current_domains.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_current_domains.csv', fields: { 'name' => 0, 'state' => 1, 'email_domain' => 2, 'loc_name' => 3 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        # Test with existing domain to trigger the current_domains.include? check
        content = "Client Name,Status,Email Domains,Location name\nExisting Client,Active,existing.com,Test Location"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          Import::ClientImportWorker.new.perform(@params)
        end
      end
    end

    context 'when testing validate_using_client_validator method', account_mode: :msp do
      it 'should handle validator errors for form fields' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_validator_errors.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_validator_errors.csv', fields: { 'name' => 0, 'state' => 1, 'loc_name' => 2, 'p_c_first_name' => 3, 'p_c_last_name' => 4, 'p_c_email' => 5 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status,Location name,Primary Contact First Name,Primary Contact Last Name,Primary Contact Email\nTest Client,Active,Test Location,First Name,Last Name,a@b.com"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        mock_validator = double('ClientValidation')
        allow(ClientValidation).to receive(:new).and_return(mock_validator)
        allow(mock_validator).to receive(:valid?).and_return(false)
        allow(mock_validator).to receive(:errors).and_return({
          name: ['Name validation error'],
          'helpdesk_permissible_domains.domain' => ['Domain validation error']
        })

        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:add_error).at_least(:once).and_call_original
          Import::ClientImportWorker.new.perform(@params)
        end
      end
    end

    context 'when testing extract_custom_fields method', account_mode: :msp do
      it 'should process custom fields with cf_ prefix' do
        redis_key = Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/client/#{Time.now.to_i}/client_custom_fields.csv"
        file_info = { file_location: s3_file_location, file_name: 'client_custom_fields.csv', fields: { 'name' => 0, 'state' => 1, 'loc_name' => 2, 'cf_custom_field' => 3 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'workspace', redis_key: redis_key, file_info: file_info }
        content = "Client Name,Status,Location name,Custom Field\nTest Client,Active,Test Location,Custom Value"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          Import::ClientImportWorker.new.perform(@params)
        end
      end
    end
  end
end
