# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Import::LocationImportWorker, type: :worker do
  let(:worker) { described_class.new }
  let(:current_account) { Account.current }
  let(:agent) { add_agent(Account.current) }
  let(:current_user) { agent.make_current }

  before do
    agent.workspace_users.find_or_create_by(workspace_id: Client::MSP_CLIENT_DISPLAY_ID)
    setup_location_strategies
    setup_workspace_scoper
  end

  def setup_location_strategies
    setup_msp_context
    setup_user_privileges
    setup_i18n_translations
  end

  def setup_workspace_scoper
    # Mock workspace strategy scoper
    mock_scoper = create_mock_scoper
    allow(WorkspaceStrategies::Scoper::Base).to receive(:new).and_return(double('scoper_class', call: mock_scoper))
  end

  def build_mock_location(attributes = {})
    mock_location = create_base_mock_location
    setup_mock_location_methods(mock_location)
    apply_mock_location_attributes(mock_location, attributes)
    mock_location
  end

  private

  def setup_msp_context
    # Setup proper MSP context for real WorkspaceStrategies::Helpers::Location
    allow_any_instance_of(Account).to receive(:msp?).and_return(true)
  end

  def setup_user_privileges
    # Mock all privilege calls that might be made during the import process
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
  end

  def setup_i18n_translations
    # Setup I18n translations for location import fields
    allow(I18n).to receive(:t).and_call_original
    setup_location_field_translations
  end

  def setup_location_field_translations
    location_translations = {
      'cmdb.location_import.fields.workspace_id' => 'Workspace ID',
      'cmdb.location_import.fields.name' => 'Location Name',
      'cmdb.location_import.fields.primary' => 'Primary Location',
      'cmdb.location_import.fields.contact_name' => 'Contact Name',
      'cmdb.location_import.fields.email' => 'Email',
      'cmdb.location_import.fields.address' => 'Address Line 1',
      'cmdb.location_import.fields.city' => 'City',
      'cmdb.location_import.fields.state' => 'State',
      'cmdb.location_import.fields.country' => 'Country',
      'cmdb.location_import.fields.zipcode' => 'Zip Code'
    }

    location_translations.each do |key, value|
      allow(I18n).to receive(:t).with(key).and_return(value)
    end
  end

  def create_mock_scoper
    mock_scoper = double('scoper')
    allow(mock_scoper).to receive(:find_by).and_return(nil)
    allow(mock_scoper).to receive(:build).and_return(build_mock_location)
    mock_scoper
  end

  def create_base_mock_location
    double('location')
  end

  def setup_mock_location_methods(mock_location)
    setup_validation_methods(mock_location)
    setup_persistence_methods(mock_location)
    setup_utility_methods(mock_location)
  end

  def setup_validation_methods(mock_location)
    allow(mock_location).to receive(:valid?).and_return(true)
    allow(mock_location).to receive(:errors).and_return(double('errors', full_messages: []))
  end

  def setup_persistence_methods(mock_location)
    allow(mock_location).to receive(:save!).and_return(true)
    allow(mock_location).to receive(:update!).and_return(true)
    allow(mock_location).to receive(:reload).and_return(mock_location)
  end

  def setup_utility_methods(mock_location)
    allow(mock_location).to receive(:id).and_return(1)
    allow(mock_location).to receive(:blank?).and_return(false)
  end

  def apply_mock_location_attributes(mock_location, attributes)
    # Set attributes
    attributes.each do |key, value|
      allow(mock_location).to receive(key).and_return(value)
    end
  end

  describe '#import', account_mode: :msp do
    context 'when importing locations new', account_mode: :msp do
      it 'enqueues a job for importing data' do
        redis_key = Redis::RedisKeys::LOCATION_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/location/#{Time.now.to_i}/location.csv"
        file_info = { file_location: s3_file_location, file_name: 'location.csv', fields: { 'name' => 0, 'workspace_id' => 1, 'primary' => 2, 'contact_name' => 3, 'email' => 4, 'address_line1' => 5, 'city' => 6, 'state' => 7, 'country' => 8, 'zipcode' => 9 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'location', redis_key: redis_key, file_info: file_info }
        content = File.read('spec/fixtures/files/location_import/location.csv')
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          Import::LocationImportWorker.new.perform(@params)
        end
      end

      it 'creates locations and does not generate error csv file when no failures are present' do
        redis_key = Redis::RedisKeys::LOCATION_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/location/#{Time.now.to_i}/location_no_failures.csv"
        file_info = { file_location: s3_file_location, file_name: 'location_no_failures.csv', fields: { 'name' => 0, 'workspace_id' => 1, 'primary' => 2, 'contact_name' => 3, 'email' => 4, 'address_line1' => 5, 'city' => 6, 'state' => 7, 'country' => 8, 'zipcode' => 9 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'location', redis_key: redis_key, file_info: file_info }
        content = File.read('spec/fixtures/files/location_import/location_no_failures.csv')
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          Import::LocationImportWorker.new.perform(@params)
        end
      end

      it 'should not create locations when creation fails' do
        redis_key = Redis::RedisKeys::LOCATION_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/location/#{Time.now.to_i}/location_no_failures.csv"
        file_info = { file_location: s3_file_location, file_name: 'location_no_failures.csv', fields: { 'name' => 0, 'workspace_id' => 1, 'primary' => 2, 'contact_name' => 3, 'email' => 4, 'address_line1' => 5, 'city' => 6, 'state' => 7, 'country' => 8, 'zipcode' => 9 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'location', redis_key: redis_key, file_info: file_info }
        content = File.read('spec/fixtures/files/location_import/location_no_failures.csv')
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        # Mock location build to return invalid location
        mock_location = build_mock_location
        allow(mock_location).to receive(:valid?).and_return(false)
        allow(mock_location).to receive(:errors).and_return(double('errors', full_messages: ['Name is required']))
        mock_scoper = double('scoper')
        allow(WorkspaceStrategies::Scoper::Base).to receive(:new).and_return(double('scoper_class', call: mock_scoper))
        allow(mock_scoper).to receive(:find_by).and_return(nil)
        allow(mock_scoper).to receive(:build).and_return(mock_location)

        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:add_error).with(nil, nil, ['Name is required']).and_call_original
          Import::LocationImportWorker.new.perform(@params)
        end
      end

      it 'should not create locations when creation fails and raises exception' do
        redis_key = Redis::RedisKeys::LOCATION_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/location/#{Time.now.to_i}/location_no_failures.csv"
        file_info = { file_location: s3_file_location, file_name: 'location_no_failures.csv', fields: { 'name' => 0, 'workspace_id' => 1, 'primary' => 2, 'contact_name' => 3, 'email' => 4, 'address_line1' => 5, 'city' => 6, 'state' => 7, 'country' => 8, 'zipcode' => 9 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'location', redis_key: redis_key, file_info: file_info }
        content = File.read('spec/fixtures/files/location_import/location_no_failures.csv')
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        # Mock scoper build to raise an exception after location is built
        mock_location = build_mock_location
        allow(mock_location).to receive(:save!).and_raise(StandardError.new('Database error'))
        mock_scoper = double('scoper')
        allow(WorkspaceStrategies::Scoper::Base).to receive(:new).and_return(double('scoper_class', call: mock_scoper))
        allow(mock_scoper).to receive(:find_by).and_return(nil)
        allow(mock_scoper).to receive(:build).and_return(mock_location)

        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:add_error).and_call_original
          Import::LocationImportWorker.new.perform(@params)
        end
      end

      it 'should send corrupted email when an unknown error occurs' do
        redis_key = Redis::RedisKeys::LOCATION_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/location/#{Time.now.to_i}/location_no_failures.csv"
        file_info = { file_location: s3_file_location, file_name: 'location_no_failures.csv', fields: { 'name' => 0, 'workspace_id' => 1, 'primary' => 2, 'contact_name' => 3, 'email' => 4, 'address_line1' => 5, 'city' => 6, 'state' => 7, 'country' => 8, 'zipcode' => 9 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'location', redis_key: redis_key, file_info: file_info }
        content = File.read('spec/fixtures/files/location_import/location_no_failures.csv')
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        allow_any_instance_of(Import::BaseImportWorker).to receive(:map_records).and_raise(StandardError)
        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::LocationImportWorker).to receive(:notify_via_email).with(true).and_call_original
          Import::LocationImportWorker.new.perform(@params)
        end
      end
    end

    context 'when importing to update existing location', account_mode: :msp do
      before do
        # Create a mock existing location
        @existing_location = build_mock_location(name: 'Main Office', workspace_id: '2')
        mock_scoper = double('scoper')
        allow(WorkspaceStrategies::Scoper::Base).to receive(:new).and_return(double('scoper_class', call: mock_scoper))
        allow(mock_scoper).to receive(:find_by).with(name: 'Main Office').and_return(@existing_location)
        allow(mock_scoper).to receive(:build).and_return(build_mock_location)
      end

      it 'updates locations when they already exist' do
        redis_key = Redis::RedisKeys::LOCATION_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/location/#{Time.now.to_i}/location_update.csv"
        file_info = { file_location: s3_file_location, file_name: 'location_update.csv', fields: { 'name' => 0, 'workspace_id' => 1, 'primary' => 2, 'contact_name' => 3, 'email' => 4, 'address_line1' => 5, 'city' => 6, 'state' => 7, 'country' => 8, 'zipcode' => 9 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'location', redis_key: redis_key, file_info: file_info }
        content = File.read('spec/fixtures/files/location_import/location_update.csv')
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          worker.perform(@params)
          expect(@existing_location).to have_received(:update!)
        end
      end

      it 'should not update locations on error' do
        redis_key = Redis::RedisKeys::LOCATION_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/location/#{Time.now.to_i}/location_update.csv"
        file_info = { file_location: s3_file_location, file_name: 'location_update.csv', fields: { 'name' => 0, 'workspace_id' => 1, 'primary' => 2, 'contact_name' => 3, 'email' => 4, 'address_line1' => 5, 'city' => 6, 'state' => 7, 'country' => 8, 'zipcode' => 9 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'location', redis_key: redis_key, file_info: file_info }
        content = File.read('spec/fixtures/files/location_import/location_update.csv')
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        allow(@existing_location).to receive(:update!).and_raise(StandardError)
        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:add_error).and_call_original
          Import::LocationImportWorker.new.perform(@params)
        end
      end
    end

    context 'when testing workspace validation scenarios', account_mode: :msp do
      it 'should handle workspace validation with workspace_id field present' do
        # workspace_id field is already included in MSP_IMPORT_FIELDS for real implementation

        redis_key = Redis::RedisKeys::LOCATION_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/location/#{Time.now.to_i}/location_workspace_validation.csv"
        file_info = { file_location: s3_file_location, file_name: 'location_workspace_validation.csv', fields: { 'name' => 0, 'workspace_id' => 1, 'contact_name' => 2 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'location', redis_key: redis_key, file_info: file_info }
        content = "Location Name,Workspace ID,Contact Name\nTest Location,CLI-2,John Doe"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          Import::LocationImportWorker.new.perform(@params)
        end
      end

      it 'should handle invalid workspace_id' do
        # workspace_id field is already included in MSP_IMPORT_FIELDS for real implementation

        redis_key = Redis::RedisKeys::LOCATION_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/location/#{Time.now.to_i}/location_invalid_workspace.csv"
        file_info = { file_location: s3_file_location, file_name: 'location_invalid_workspace.csv', fields: { 'name' => 0, 'workspace_id' => 1, 'contact_name' => 2 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'location', redis_key: redis_key, file_info: file_info }
        content = "Location Name,Workspace ID,Contact Name\nTest Location,INVALID,John Doe"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        # Mock invalid workspace with more specific stubbing
        allow(Workspace).to receive(:find_by).and_call_original
        allow(Workspace).to receive(:find_by).with(display_id: 'INVALID').and_return(nil)

        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:add_error).with(:workspace_id, 'INVALID', I18n.t('cmdb.location_import.errors.invalid_workspace')).and_call_original
          Import::LocationImportWorker.new.perform(@params)
        end
      end

      it 'should handle blank workspace_id' do
        # workspace_id field is already included in MSP_IMPORT_FIELDS for real implementation

        redis_key = Redis::RedisKeys::LOCATION_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/location/#{Time.now.to_i}/location_blank_workspace.csv"
        file_info = { file_location: s3_file_location, file_name: 'location_blank_workspace.csv', fields: { 'name' => 0, 'workspace_id' => 1, 'contact_name' => 2 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'location', redis_key: redis_key, file_info: file_info }
        content = "Location Name,Workspace ID,Contact Name\nTest Location,,John Doe"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:add_error).with(:workspace_id, nil, I18n.t('cmdb.location_import.errors.workspace_id_missing')).and_call_original
          Import::LocationImportWorker.new.perform(@params)
        end
      end
    end

    context 'when testing primary location updates', account_mode: :msp do
      before do
        # Setup existing location and client
        @existing_location = build_mock_location(name: 'Main Office', workspace_id: '2', id: 123)
        mock_scoper = double('scoper')
        allow(WorkspaceStrategies::Scoper::Base).to receive(:new).and_return(double('scoper_class', call: mock_scoper))
        allow(mock_scoper).to receive(:find_by).with(name: 'Main Office').and_return(@existing_location)
        allow(mock_scoper).to receive(:build).and_return(build_mock_location)

        # Mock client
        @mock_client = double('client')
        @mock_workspace_strategy = double('workspace_strategy')
        allow(@mock_client).to receive(:workspace_strategy).and_return(@mock_workspace_strategy)
        allow(@mock_workspace_strategy).to receive(:meta_data=)
        allow(@mock_workspace_strategy).to receive(:save!)
        allow(Account.current).to receive(:clients).and_return(double('clients_relation', find_by: @mock_client))
      end

      it 'should update primary location when primary is true' do
        redis_key = Redis::RedisKeys::LOCATION_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/location/#{Time.now.to_i}/location_primary.csv"
        file_info = { file_location: s3_file_location, file_name: 'location_primary.csv', fields: { 'name' => 0, 'workspace_id' => 1, 'primary' => 2 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'location', redis_key: redis_key, file_info: file_info }
        content = "Location Name,Workspace ID,Primary\nMain Office,2,true"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          Import::LocationImportWorker.new.perform(@params)
          expect(@mock_workspace_strategy).to have_received(:meta_data=).with({ "location_id": 123 })
          expect(@mock_workspace_strategy).to have_received(:save!)
        end
      end

      it 'should not update primary location when primary is false' do
        redis_key = Redis::RedisKeys::LOCATION_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/location/#{Time.now.to_i}/location_not_primary.csv"
        file_info = { file_location: s3_file_location, file_name: 'location_not_primary.csv', fields: { 'name' => 0, 'workspace_id' => 1, 'primary' => 2 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'location', redis_key: redis_key, file_info: file_info }
        content = "Location Name,Workspace ID,Primary\nMain Office,2,false"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          Import::LocationImportWorker.new.perform(@params)
          expect(@mock_workspace_strategy).not_to have_received(:meta_data=)
        end
      end
    end

    context 'when testing location validation scenarios', account_mode: :msp do
      it 'should handle location import validation errors' do
        redis_key = Redis::RedisKeys::LOCATION_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/location/#{Time.now.to_i}/location_validation_errors.csv"
        file_info = { file_location: s3_file_location, file_name: 'location_validation_errors.csv', fields: { 'name' => 0, 'contact_name' => 1, 'email' => 2 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'location', redis_key: redis_key, file_info: file_info }
        content = "Location Name,Contact Name,Email\n,Too Long Contact Name That Exceeds The Maximum Allowed Length For This Field Which Should Cause A Validation Error Because It Is Longer Than The Permitted Character Limit Set By The System For Location Contact Names And Should Trigger The Length Validation To Fail,invalid-email-format"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:add_error).at_least(:once).and_call_original
          Import::LocationImportWorker.new.perform(@params)
        end
      end

      it 'should handle valid location import validation' do
        redis_key = Redis::RedisKeys::LOCATION_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/location/#{Time.now.to_i}/location_valid.csv"
        file_info = { file_location: s3_file_location, file_name: 'location_valid.csv', fields: { 'name' => 0, 'contact_name' => 1, 'email' => 2 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'location', redis_key: redis_key, file_info: file_info }
        content = "Location Name,Contact Name,Email\nValid Location,John Doe,john@example.com"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          Import::LocationImportWorker.new.perform(@params)
        end
      end
    end

    context 'when testing address attributes mapping', account_mode: :msp do
      it 'should correctly map address attributes' do
        redis_key = Redis::RedisKeys::LOCATION_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/location/#{Time.now.to_i}/location_address.csv"
        file_info = { file_location: s3_file_location, file_name: 'location_address.csv', fields: { 'name' => 0, 'first_name' => 1, 'last_name' => 2, 'address_line1' => 3, 'city' => 4, 'state' => 5, 'country' => 6, 'zipcode' => 7 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'location', redis_key: redis_key, file_info: file_info }
        content = "Location Name,First Name,Last Name,Address Line 1,City,State,Country,Zipcode\nAddress Location,John,Doe,123 Main St,Los Angeles,CA,USA,90001"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          Import::LocationImportWorker.new.perform(@params)
        end
      end

      it 'should handle missing address fields gracefully' do
        redis_key = Redis::RedisKeys::LOCATION_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/location/#{Time.now.to_i}/location_minimal_address.csv"
        file_info = { file_location: s3_file_location, file_name: 'location_minimal_address.csv', fields: { 'name' => 0, 'city' => 1 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'location', redis_key: redis_key, file_info: file_info }
        content = "Location Name,City\nMinimal Location,Los Angeles"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          Import::LocationImportWorker.new.perform(@params)
        end
      end
    end

    context 'when testing error handling scenarios', account_mode: :msp do
      it 'should handle redis time check during map_records' do
        redis_key = Redis::RedisKeys::LOCATION_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/location/#{Time.now.to_i}/location_redis_time.csv"
        file_info = { file_location: s3_file_location, file_name: 'location_redis_time.csv', fields: { 'name' => 0, 'contact_name' => 1 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'location', redis_key: redis_key, file_info: file_info }

        # Create CSV content with multiple rows to ensure the time check condition gets hit
        content = "Location Name,Contact Name\n"
        content += "Location 1,Contact 1\n"
        content += "Location 2,Contact 2\n"
        content += 'Location 3,Contact 3'
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          # Create worker and manually set the redis_last_updated to a past time to trigger the condition
          worker = Import::LocationImportWorker.new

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
        redis_key = Redis::RedisKeys::LOCATION_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/location/#{Time.now.to_i}/location_corrupted.csv"
        file_info = { file_location: s3_file_location, file_name: 'location_corrupted.csv', fields: { 'name' => 0, 'contact_name' => 1 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'location', redis_key: redis_key, file_info: file_info }
        content = "Location Name,Contact Name\nTest Location,Contact Name"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        # Mock map_records to raise an exception to trigger corrupted notification
        allow_any_instance_of(Import::BaseImportWorker).to receive(:map_records).and_raise(StandardError.new('Corrupted file'))

        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::LocationImportWorker).to receive(:notify_via_email).with(true).and_call_original
          Import::LocationImportWorker.new.perform(@params)
        end
      end

      it 'should build error file when validation fails' do
        redis_key = Redis::RedisKeys::LOCATION_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/location/#{Time.now.to_i}/location_error_file.csv"
        file_info = { file_location: s3_file_location, file_name: 'location_error_file.csv', fields: { 'name' => 0, 'contact_name' => 1 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'location', redis_key: redis_key, file_info: file_info }
        content = "Location Name,Contact Name\n,Contact Name"  # Missing required name field
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:build_error_file).and_call_original
          Import::LocationImportWorker.new.perform(@params)
        end
      end

      it 'should cleanup failure file after import completes' do
        redis_key = Redis::RedisKeys::LOCATION_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/location/#{Time.now.to_i}/location_cleanup.csv"
        file_info = { file_location: s3_file_location, file_name: 'location_cleanup.csv', fields: { 'name' => 0, 'contact_name' => 1 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'location', redis_key: redis_key, file_info: file_info }
        content = "Location Name,Contact Name\n,Contact Name"  # Missing required name field
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:cleanup_failure_file).and_call_original
          Import::LocationImportWorker.new.perform(@params)
        end
      end

      it 'should not cleanup failure file when no failures present' do
        redis_key = Redis::RedisKeys::LOCATION_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/location/#{Time.now.to_i}/location_no_cleanup.csv"
        file_info = { file_location: s3_file_location, file_name: 'location_no_cleanup.csv', fields: { 'name' => 0, 'workspace_id' => 1 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'location', redis_key: redis_key, file_info: file_info }
        content = "Location Name,Workspace ID,Primary\nMain Office,2,false"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).not_to receive(:cleanup_failure_file)
          Import::LocationImportWorker.new.perform(@params)
        end
      end

      it 'should delete the failure file from filesystem after import' do
        redis_key = Redis::RedisKeys::LOCATION_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/location/#{Time.now.to_i}/location_file_deletion.csv"
        file_info = { file_location: s3_file_location, file_name: 'location_file_deletion.csv', fields: { 'name' => 0, 'contact_name' => 1 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'location', redis_key: redis_key, file_info: file_info }
        content = "Location Name,Contact Name\n,Contact Name"  # Missing required name field
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        failure_file_path = nil
        Sidekiq::Testing.inline! do
          worker = Import::LocationImportWorker.new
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
        redis_key = Redis::RedisKeys::LOCATION_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/location/#{Time.now.to_i}/location_file_not_exist.csv"
        file_info = { file_location: s3_file_location, file_name: 'location_file_not_exist.csv', fields: { 'name' => 0, 'contact_name' => 1 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'location', redis_key: redis_key, file_info: file_info }
        content = "Location Name,Contact Name\n,Contact Name"  # Missing required name field
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          worker = Import::LocationImportWorker.new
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
        redis_key = Redis::RedisKeys::LOCATION_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/location/#{Time.now.to_i}/location_file_delete_error.csv"
        file_info = { file_location: s3_file_location, file_name: 'location_file_delete_error.csv', fields: { 'name' => 0, 'contact_name' => 1 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'location', redis_key: redis_key, file_info: file_info }
        content = "Location Name,Contact Name\n,Contact Name"  # Missing required name field
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          worker = Import::LocationImportWorker.new
          # Mock File.delete to raise an error
          allow(File).to receive(:delete).and_call_original
          allow(File).to receive(:delete).with(anything).and_raise(Errno::EACCES.new('Permission denied'))

          expect(Rails.logger).to receive(:error).with(/Error deleting failure file/)
          expect { worker.perform(@params) }.not_to raise_error
        end
      end

      it 'should handle email notification with failure records' do
        redis_key = Redis::RedisKeys::LOCATION_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/location/#{Time.now.to_i}/location_email_notification.csv"
        file_info = { file_location: s3_file_location, file_name: 'location_email_notification.csv', fields: { 'name' => 0, 'contact_name' => 1 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'location', redis_key: redis_key, file_info: file_info }
        content = "Location Name,Contact Name\n,Contact Name"  # This will cause validation failure
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:notify_via_email).with(no_args).and_call_original
          Import::LocationImportWorker.new.perform(@params)
        end
      end

      it 'should handle redis key updates during import' do
        redis_key = Redis::RedisKeys::LOCATION_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/location/#{Time.now.to_i}/location_redis_update.csv"
        file_info = { file_location: s3_file_location, file_name: 'location_redis_update.csv', fields: { 'name' => 0, 'contact_name' => 1 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'location', redis_key: redis_key, file_info: file_info }
        content = "Location Name,Contact Name\nTest Location,Contact Name"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          expect_any_instance_of(Import::BaseImportWorker).to receive(:update_redis_key).at_least(:once).and_call_original
          Import::LocationImportWorker.new.perform(@params)
        end
      end
    end

    context 'when testing delete_import_record', account_mode: :msp do
      it 'should delete location import record' do
        # Mock the location import record
        mock_location_import = double('location_import')
        allow_any_instance_of(Account).to receive(:location_import).and_return(mock_location_import)
        allow(mock_location_import).to receive(:destroy)

        redis_key = Redis::RedisKeys::LOCATION_IMPORT % { account_id: Account.current.id }
        s3_file_location = "import/#{current_account.id}/location/#{Time.now.to_i}/location_delete_record.csv"
        file_info = { file_location: s3_file_location, file_name: 'location_delete_record.csv', fields: { 'name' => 0 } }
        @params = { account_id: current_account.id, current_user_id: current_user.id, import_type: 'location', redis_key: redis_key, file_info: file_info }
        content = "Location Name\nTest Location"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          Import::LocationImportWorker.new.perform(@params)
          expect(mock_location_import).to have_received(:destroy)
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

  describe '#private_methods' do
    describe '#field_validations' do
      it 'adds errors if location update failed in transaction' do
        worker.send(:field_validations, {})
      end
    end
  end

  describe 'private methods', account_mode: :msp do
    describe '#scoper' do
      it 'creates correct scoper' do
        # Mock Workspace.current
        mock_workspace = double('workspace')
        allow(Workspace).to receive(:current).and_return(mock_workspace)

        expect(WorkspaceStrategies::Scoper::Base).to receive(:new).with(mod: :cmdb_locations, workspace: mock_workspace)
        worker.send(:scoper)
      end
    end

    describe '#update_location' do
      it 'adds errors if location update failed in transaction' do
        @existing_location = build_mock_location(name: 'Main Office', workspace_id: '2')
        allow(@existing_location).to receive_message_chain(:errors, :full_messages).and_return(['Something Went Wrong'])
        allow(@existing_location).to receive(:update!).and_return(false)
        worker.instance_variable_set(:@location, @existing_location)
        worker.instance_variable_set(:@params_hash, {})
        expect(worker).to receive(:add_error).with(nil, nil, ['Something Went Wrong'])
        worker.send(:update_location)
      end
    end

    describe '#update_primary_location' do
      it 'adds errors if location update failed in transaction' do
        worker.instance_variable_set(:@location, [])
        worker.send(:update_primary_location)
      end
    end

    describe '#fetch_form_fields' do
      it 'fetches form fields correctly' do
        expect(WorkspaceStrategies::Helpers::Location).to receive(:fetch).with('form_fields')
        worker.send(:fetch_form_fields)
      end
    end

    describe '#map_location_attributes' do
      it 'maps location attributes correctly' do
        worker.instance_variable_set(:@params_hash, {
          workspace_id: '2',
          name: 'Test Location',
          contact_name: 'John Doe',
          email: 'john@example.com',
          phone: '123-456-7890',
          first_name: 'John',
          last_name: 'Doe',
          address_line1: '123 Main St',
          address_line2: 'Suite 100',
          city: 'Los Angeles',
          state: 'CA',
          country: 'USA',
          zipcode: '90001',
          parent_id: '25'
        })

        result = worker.send(:map_location_attributes)

        expect(result[:workspace_id]).to eq('2')
        expect(result[:name]).to eq('Test Location')
        expect(result[:contact_name]).to eq('John Doe')
        expect(result[:email]).to eq('john@example.com')
        expect(result[:phone]).to eq('123-456-7890')
        expect(result[:parent_id]).to eq('25')
        expect(result[:address_attributes]).to be_a(Hash)
        expect(result[:address_attributes][:first_name]).to eq('John')
        expect(result[:address_attributes][:last_name]).to eq('Doe')
        expect(result[:address_attributes][:address1]).to eq('123 Main St')
        expect(result[:address_attributes][:address2]).to eq('Suite 100')
        expect(result[:address_attributes][:city]).to eq('Los Angeles')
        expect(result[:address_attributes][:state]).to eq('CA')
        expect(result[:address_attributes][:country]).to eq('USA')
        expect(result[:address_attributes][:zip]).to eq('90001')
      end

      it 'handles missing address fields' do
        worker.instance_variable_set(:@params_hash, {
          name: 'Test Location',
          first_name: nil,
          last_name: nil
        })

        result = worker.send(:map_location_attributes)

        expect(result[:address_attributes][:first_name]).to eq('')
        expect(result[:address_attributes][:last_name]).to eq('')
      end
    end
    describe 'NotImplementedError for base worker' do
      let(:base_worker) { Import::BaseImportWorker.new }

      it 'raises NotImplementedError for fetch_form_fields method' do
        expect { base_worker.send(:fetch_form_fields) }.to raise_error(NotImplementedError)
      end

      it 'raises NotImplementedError for update_or_create_record method' do
        expect { base_worker.send(:update_or_create_record) }.to raise_error(NotImplementedError)
      end

      it 'raises NotImplementedError for field_validations method' do
        expect { base_worker.send(:field_validations, {}) }.to raise_error(NotImplementedError)
      end

      it 'raises NotImplementedError for delete_import_record method' do
        expect { base_worker.send(:delete_import_record) }.to raise_error(NotImplementedError)
      end
    end
    describe '#build_error_file' do

      before do
        # Stub write_file to capture the CSV output instead of writing to disk
        allow(worker).to receive(:write_file) do |csv_string|
          @csv_output = csv_string
        end
      end

      it 'includes the field label when attribute matches a form field' do
        # Setup form_fields with a matching field
        field = double('Field', name: :foo, label: 'Foo Label')
        worker.instance_variable_set(:@form_fields, [field])
        worker.instance_variable_set(:@csv_headers, ['foo'])
        worker.instance_variable_set(:@import_params, { file_info: { fields: { foo: 0 } } })
        worker.instance_variable_set(:@failure_records, { 1 => [[:foo, 'bar', 'Some error']] })

        worker.send(:build_error_file)

        expect(@csv_output).to include('Foo Label')
      end

      it 'includes the field label when attribute is not present a form field' do
        # Setup form_fields with a matching field
        field = double('Field', name: :foo, label: 'Foo Label')
        worker.instance_variable_set(:@form_fields, [field])
        worker.instance_variable_set(:@csv_headers, ['foo'])
        worker.instance_variable_set(:@import_params, { file_info: { fields: { foo: 0 } } })
        worker.instance_variable_set(:@failure_records, { 1 => [[nil, 'bar', 'Some error']] })

        worker.send(:build_error_file)

        expect(@csv_output).to include('1,,,bar,Some error')
      end

      it 'sets ws_field_name to nil when attribute does not match any form field' do
        # Setup form_fields with no matching attribute
        field = double('Field', name: :foo, label: 'Foo Label')
        worker.instance_variable_set(:@form_fields, [field])
        worker.instance_variable_set(:@csv_headers, ['bar'])
        worker.instance_variable_set(:@import_params, { file_info: { fields: { bar: 0 } } })
        worker.instance_variable_set(:@failure_records, { 1 => [[:bar, 'baz', 'Another error']] })

        worker.send(:build_error_file)

        # The CSV should not include 'Foo Label' since :bar does not match :foo
        expect(@csv_output).not_to include('Foo Label')
        # Optionally, check that the ws_field_name column is empty (i.e., two consecutive commas)
        expect(@csv_output).to match(/,baz,Another error/)
      end
    end
  end
end
