# frozen_string_literal: true
require 'rails_helper'
RSpec.describe LocationImportController, type: :controller, v2_controller: true do
  include Itil::OthersRedis

  before do
    setup
    stub_private_api
    allow(controller).to receive(:esm_allowed?).and_return(true)
    allow_any_instance_of(User).to receive(:user_workspaces).and_return(Account.current.workspaces)
    allow_any_instance_of(Account).to receive(:msp?).and_return(true)
    setup_location_strategies
  end

  def setup_location_strategies
    setup_msp_context
    setup_user_privileges
    setup_i18n_translations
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

  describe 'GET #sample_csv', account_mode: :msp do
    it 'returns a sample CSV file' do
      get :sample_csv
      expect(response).to have_http_status(:success)
      expect(response.header['Content-Disposition']).to include('location-sample.csv')
    end
  end

  describe 'GET #import_status', account_mode: :msp do
    it 'returns the import status when import is not running' do
      allow(controller).to receive(:import_running?).and_return(false)

      get :import_status, format: :json
      expect(response).to have_http_status(:success)
      response_body = JSON.parse(response.body)
      expect(response_body).to include('success' => true, 'import_running' => false)
    end

    it 'returns the import status when an import is running' do
      allow(controller).to receive(:import_running?).and_return(true)
      set_others_hash_keys("fs:account:#{current_account.id}:location_import", [:total, 10, :created, 5, :updated, 3, :failed, 1, :user, current_account.users.last.id, :import_in_progress, true, :started_at, Time.zone.now])

      get :import_status, format: :json
      expect(response).to have_http_status(:success)
      response_body = JSON.parse(response.body)
      expect(response_body).to include('success' => true, 'import_running' => true)
    end

    it 'returns the import status when an import is running but initiating user is not present' do
      allow(controller).to receive(:import_running?).and_return(true)
      set_others_hash_keys("fs:account:#{current_account.id}:location_import", [:total, 10, :created, 5, :updated, 3, :failed, 1, :user, current_account.users.last.id + 1, :import_in_progress, true, :started_at, Time.zone.now])

      get :import_status, format: :json
      expect(response).to have_http_status(:success)
      response_body = JSON.parse(response.body)
      expect(response_body).to include('success' => true, 'import_running' => true)
    end
  end

  describe 'POST #map_fields', account_mode: :msp do
    it 'maps fields from the uploaded CSV file' do
      content = Base64.encode64(File.read('spec/fixtures/files/location_import/location.csv'))
      post(:map_fields, params: { content: content, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'location.csv' }, format: :json)
      expect(response).to have_http_status(:success)
      json_data = JSON.parse(response.body)
      expect(true).to(eq(json_data['success']))
    end

    it 'fails when file does not have minimum required rows' do
      content_min = Base64.encode64("line\n")
      post(:map_fields, params: { content: content_min, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'location.csv' }, format: :json)
      expect(response).to have_http_status(:bad_request)
    end

    it 'fails when file exceeds max rows count' do
      # Create a CSV with more than MAX_ROW_COUNT (1000) rows
      csv_header = "Location Name,Workspace ID,Primary,Contact Name,Email,Address Line 1,City,State,Country,Zipcode\n"
      csv_rows = ''
      10001.times do |i|
        csv_rows += "Location #{i + 1},#{1000 + i},false,Contact #{i + 1},contact#{i + 1}@company.com,#{i + 1} Main St,City #{i + 1},State #{i + 1},Country #{i + 1},#{10000 + i}\n"
      end
      large_csv_content = csv_header + csv_rows
      content_max = Base64.encode64(large_csv_content)

      post(:map_fields, params: { content: content_max, content_updated_at: 1736131595, content_file_size: large_csv_content.bytesize, content_type: 'text/csv', content_file_name: 'location.csv' }, format: :json)
      expect(response).to have_http_status(:bad_request)
    end

    it 'fails when file if not a csv file' do
      invalid_csv_content = Base64.encode64("\x89PNG\r\n\x1A\n\x00")
      post(:map_fields, params: { content: invalid_csv_content, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'location.csv' }, format: :json)
      expect(response).to have_http_status(:bad_request)
    end
  end

  describe 'POST #enqueue_job', account_mode: :msp do
    it 'enqueues a job for importing data' do
      content = Base64.encode64(File.read('spec/fixtures/files/location_import/location.csv'))
      post(:map_fields, params: { content: content, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'location.csv' }, format: :json)

      post(:enqueue_job, params: { fields: { 'name' => 0, 'workspace_id' => 1, 'primary' => 2, 'contact_name' => 3, 'email' => 4, 'address_line1' => 5, 'city' => 6, 'state' => 7, 'country' => 8, 'zipcode' => 9 } }, format: :json)
      expect(response).to have_http_status(:accepted)
      json_data = JSON.parse(response.body)
      expect(true).to(eq(json_data['success']))
      Account.current.location_import&.destroy
    end

    it 'should not succeed when the session is not set' do
      post(:enqueue_job, params: { fields: { 'name' => 0, 'workspace_id' => 1, 'primary' => 2, 'contact_name' => 3, 'email' => 4, 'address_line1' => 5, 'city' => 6, 'state' => 7, 'country' => 8, 'zipcode' => 9 } }, format: :json)
      expect(response).to have_http_status(:bad_request)
      json_data = JSON.parse(response.body)
      expect(false).to(eq(json_data['success']))
    end

    it 'should not succeed when an import is already running' do
      content = Base64.encode64(File.read('spec/fixtures/files/location_import/location.csv'))
      post(:map_fields, params: { content: content, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'location.csv' }, format: :json)
      allow(controller).to receive(:import_running?).and_return(true)
      post(:enqueue_job, params: { fields: { 'name' => 0, 'workspace_id' => 1, 'primary' => 2, 'contact_name' => 3, 'email' => 4, 'address_line1' => 5, 'city' => 6, 'state' => 7, 'country' => 8, 'zipcode' => 9 } }, format: :json)
      expect(response).to have_http_status(:bad_request)
      json_data = JSON.parse(response.body)
      expect(false).to(eq(json_data['success']))
    end

    it 'should not succeed when fields are not mapped' do
      content = Base64.encode64(File.read('spec/fixtures/files/location_import/location.csv'))
      post(:map_fields, params: { content: content, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'location.csv' }, format: :json)

      # Test with empty fields to trigger fields_mapped? to return false
      post(:enqueue_job, params: { fields: {} }, format: :json)
      expect(response).to have_http_status(:bad_request)
      json_data = JSON.parse(response.body)
      expect(false).to(eq(json_data['success']))
    end

    it 'should not succeed when fields parameter is missing' do
      content = Base64.encode64(File.read('spec/fixtures/files/location_import/location.csv'))
      post(:map_fields, params: { content: content, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'location.csv' }, format: :json)

      # Test without fields parameter to trigger fields_mapped? to return false
      post(:enqueue_job, params: {}, format: :json)
      expect(response).to have_http_status(:bad_request)
      json_data = JSON.parse(response.body)
      expect(false).to(eq(json_data['success']))
    end

    it 'should handle exceptions during job enqueueing and call cleanup_file' do
      content = Base64.encode64(File.read('spec/fixtures/files/location_import/location.csv'))
      post(:map_fields, params: { content: content, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'location.csv' }, format: :json)

      # Mock SidekiqWorker.enqueue to raise an exception
      allow(SidekiqWorker).to receive(:enqueue).and_raise(StandardError.new('Enqueue error'))
      allow(Rails.logger).to receive(:error)
      allow(controller).to receive(:cleanup_file)

      post(:enqueue_job, params: { fields: { 'name' => 0, 'workspace_id' => 1, 'primary' => 2, 'contact_name' => 3, 'email' => 4, 'address_line1' => 5, 'city' => 6, 'state' => 7, 'country' => 8, 'zipcode' => 9 } }, format: :json)
      expect(response).to have_http_status(:accepted)
      expect(Rails.logger).to have_received(:error).with(/Error while enqueuing job/)
      expect(controller).to have_received(:cleanup_file)
    end
  end

  describe 'POST #map_fields with storage errors', account_mode: :msp do
    it 'handles exceptions during file storage' do
      content = Base64.encode64(File.read('spec/fixtures/files/location_import/location.csv'))

      # Mock CloudAdapter::Storage.store to raise an exception
      allow(CloudAdapter::Storage).to receive(:store).and_raise(StandardError.new('Storage error'))
      allow(Rails.logger).to receive(:error)

      post(:map_fields, params: { content: content, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'location.csv' }, format: :json)
      expect(Rails.logger).to have_received(:error).with(/Error while storing import file/)
    end
  end

  describe 'transform_form_fields method', account_mode: :msp do
    it 'should transform location form fields correctly' do
      result = controller.send(:transform_form_fields)

      expect(result).to be_an(Array)
      expect(result.length).to be > 0
      expect(result.first).to have_key(:name)
      expect(result.first).to have_key(:label)
      expect(result.first).to have_key(:required)

      # Check that workspace_id field is present (should be first in MSP fields)
      workspace_field = result.find { |field| field[:name] == 'workspace_id' }
      expect(workspace_field).to be_present
      expect(workspace_field[:required]).to be_truthy

      # Check that name field is present and required
      name_field = result.find { |field| field[:name] == 'name' }
      expect(name_field).to be_present
      expect(name_field[:required]).to be_truthy
    end

    it 'should include all expected MSP location import fields' do
      result = controller.send(:transform_form_fields)
      field_names = result.map { |field| field[:name] }

      expect(field_names).to include('workspace_id', 'name', 'primary', 'contact_name', 'email', 'address_line1', 'city', 'state', 'country', 'zipcode')
    end
  end

  describe 'import_running? method coverage', account_mode: :msp do
    it 'returns true when import_scoper is present' do
      allow(controller).to receive(:import_scoper).and_return(double('import', present?: true))
      expect(controller.send(:import_running?)).to be_truthy
    end

    it 'returns false when import_scoper is not present' do
      allow(controller).to receive(:import_scoper).and_return(nil)
      expect(controller.send(:import_running?)).to be_falsey
    end
  end

  describe '#header_fields - when account mode is ITSM' do
    it 'returns the correct header fields' do
      headers = controller.send(:header_fields)
      expect(headers).to include('Location Name', 'Primary Location')
      expect(headers).not_to include('Workspace ID')
    end
  end

  describe 'private methods', account_mode: :msp do
    describe '#header_fields' do
      it 'returns the correct header fields' do
        headers = controller.send(:header_fields)
        expect(headers).to be_an(Array)
        expect(headers).to include('Workspace ID', 'Location Name', 'Primary Location')
      end
    end

    describe '#import_module' do
      it 'returns location' do
        expect(controller.send(:import_module)).to eq('location')
      end
    end

    describe '#load_redis_key' do
      it 'returns the correct redis key' do
        key = controller.send(:load_redis_key)
        expect(key).to eq("fs:account:#{current_account.id}:location_import")
      end
    end

    describe '#worker_job_class' do
      it 'returns Import::LocationImportWorker' do
        expect(controller.send(:worker_job_class)).to eq(Import::LocationImportWorker)
      end
    end

    describe '#header_hash' do
      it 'returns correct hash array for valid header and data row' do
        header_row = %w[Name Email]
        controller.instance_variable_set(:@rows, [header_row, %w[Alice alice@example.com]])
        result = controller.send(:header_hash, header_row)
        expect(result).to eq([
          { name: 'Name', id: 0, value: 'Alice' },
          { name: 'Email', id: 1, value: 'alice@example.com' }
        ])
      end

      it 'handles header row with nil or blank values' do
        header_row = ['Name', nil, '']
        controller.instance_variable_set(:@rows, [header_row, ['Alice', nil, '']])
        result = controller.send(:header_hash, header_row)
        expect(result).to eq([
          { name: 'Name', id: 0, value: 'Alice' },
          { name: nil, id: 1, value: nil },
          { name: '', id: 2, value: '' }
        ])
      end

      it 'handles missing data row (no @rows[1])' do
        header_row = %w[Name Email]
        controller.instance_variable_set(:@rows, [header_row])
        result = controller.send(:header_hash, header_row)
        expect(result).to eq([
          { name: 'Name', id: 0, value: nil },
          { name: 'Email', id: 1, value: nil }
        ])
      end

      it 'returns empty array for empty header row' do
        header_row = []
        controller.instance_variable_set(:@rows, [header_row, []])
        result = controller.send(:header_hash, header_row)
        expect(result).to eq([])
      end
    end
  end

  describe 'NotImplementedError coverage for base class methods', account_mode: :msp do
    let(:base_controller) { ImportController.new }

    before do
      allow(base_controller).to receive(:current_account).and_return(current_account)
      allow(base_controller).to receive(:current_user).and_return(current_user)
    end

    it 'raises NotImplementedError for header_fields' do
      expect { base_controller.send(:header_fields) }.to raise_error(NotImplementedError)
    end

    it 'raises NotImplementedError for transform_form_fields' do
      expect { base_controller.send(:transform_form_fields) }.to raise_error(NotImplementedError)
    end

    it 'raises NotImplementedError for import_module' do
      expect { base_controller.send(:import_module) }.to raise_error(NotImplementedError)
    end

    it 'raises NotImplementedError for import_scoper' do
      expect { base_controller.send(:import_scoper) }.to raise_error(NotImplementedError)
    end

    it 'raises NotImplementedError for load_redis_key' do
      expect { base_controller.send(:load_redis_key) }.to raise_error(NotImplementedError)
    end

    it 'raises NotImplementedError for save_new_import' do
      expect { base_controller.send(:save_new_import) }.to raise_error(NotImplementedError)
    end

    it 'raises NotImplementedError for worker_job_class' do
      expect { base_controller.send(:worker_job_class) }.to raise_error(NotImplementedError)
    end
  end
end
