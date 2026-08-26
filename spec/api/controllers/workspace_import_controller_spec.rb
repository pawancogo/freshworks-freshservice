# frozen_string_literal: true
require 'rails_helper'
RSpec.describe WorkspaceImportController, type: :controller, v2_controller: true do
  include Itil::OthersRedis

  let(:json_response) { JSON.parse(File.read('spec/fixtures/files/workspace_form/workspace_form_api_response.json')).symbolize_keys! }
  let(:workspace_form_fields) do
    fields = []
    respose = json_response[:workspace_form_fields]
    respose.each do |field_params|
      field_params.symbolize_keys! if field_params.respond_to? 'symbolize_keys!'
      nested_fields = field_params[:fields]
      field_params[:fields] = []
      new_field = Object.const_get(WorkspaceForm::FIELD_CLASS).new field_params
      new_field._parent_form = self
      new_field.send('fields=', nested_fields, true)
      fields << new_field
    end
    fields
  end

  before do
    setup
    stub_private_api
    allow(controller).to receive(:esm_allowed?).and_return(true)
    allow_any_instance_of(User).to receive(:user_workspaces).and_return(Account.current.workspaces)
    allow_any_instance_of(Account).to receive(:msp?).and_return(true)
    workspace_form_setup
  end

  def workspace_form_setup
    @workspace_form = current_account.build_workspace_form(name: 'Workspace Form'.freeze, fields: FormService::ClientFields.get_default_fields)
    allow_any_instance_of(Account).to receive(:workspace_form).and_return(@workspace_form)
    allow_any_instance_of(WorkspaceForm).to receive(:fields).and_return(workspace_form_fields)
  end

  describe 'GET #sample_csv' do
    it 'returns a sample CSV file' do
      get :sample_csv
      expect(response).to have_http_status(:success)
      expect(response.header['Content-Disposition']).to include('workspace-sample.csv')
    end
  end

  describe 'GET #import_status' do
    it 'returns the import status when import is not running' do
      allow(controller).to receive(:import_running?).and_return(false)
      # allow(controller).to receive(:current_import_status).and_return({ total: 10, created: 5, updated: 3, failed: 2, user: 'Test User', started_at: Time.zone.now })

      get :import_status, format: :json
      expect(response).to have_http_status(:success)
      response_body = JSON.parse(response.body)
      expect(response_body).to include('success' => true, 'import_running' => false)
    end

    it 'returns the import status when an import is running' do
      allow(controller).to receive(:import_running?).and_return(true)
      set_others_hash_keys("WORKSPACE_IMPORT:#{current_account.id}", [:total, 10, :created, 5, :updated, 3, :failed, 1, :user, current_account.users.last.id, :import_in_progress, true, :started_at, Time.zone.now])

      get :import_status, format: :json
      expect(response).to have_http_status(:success)
      response_body = JSON.parse(response.body)
      expect(response_body).to include('success' => true, 'import_running' => true)
    end

    it 'returns the import status when an import is running but initiating user is not present' do
      allow(controller).to receive(:import_running?).and_return(true)
      set_others_hash_keys("WORKSPACE_IMPORT:#{current_account.id}", [:total, 10, :created, 5, :updated, 3, :failed, 1, :user, current_account.users.last.id + 1, :import_in_progress, true, :started_at, Time.zone.now])

      get :import_status, format: :json
      expect(response).to have_http_status(:success)
      response_body = JSON.parse(response.body)
      expect(response_body).to include('success' => true, 'import_running' => true)
    end
  end

  describe 'POST #map_fields' do
    it 'maps fields from the uploaded CSV file' do
      content = Base64.encode64(File.read('spec/fixtures/files/clients_import/client.csv'))
      post(:map_fields, params: { content: content, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'client.csv' }, format: :json)
      expect(response).to have_http_status(:success)
      json_data = JSON.parse(response.body)
      expect(true).to(eq(json_data['success']))
    end

    it 'fails when file does not have minimum required rows' do
      content_min = Base64.encode64("line\n")
      post(:map_fields, params: { content: content_min, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'client.csv' }, format: :json)
      expect(response).to have_http_status(:bad_request)
    end

    it 'fails when file exceeds max rows count' do
      content_max = Base64.encode64(File.read('spec/fixtures/files/clients_import/client.csv') * 300)
      post(:map_fields, params: { content: content_max, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'client.csv' }, format: :json)
      expect(response).to have_http_status(:bad_request)
    end

    it 'fails when file if not a csv file' do
      invalid_csv_content = Base64.encode64("\x89PNG\r\n\x1A\n\x00")
      post(:map_fields, params: { content: invalid_csv_content, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'client.csv' }, format: :json)
      expect(response).to have_http_status(:bad_request)
    end
  end

  describe 'POST #enqueue_job' do
    it 'enqueues a job for importing data' do
      content = Base64.encode64(File.read('spec/fixtures/files/clients_import/client.csv'))
      post(:map_fields, params: { content: content, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'client.csv' }, format: :json)

      post(:enqueue_job, params: { fields: { 'name' => 0, 'state' => 1, 'description' => 2, 'p_c_first_name' => 3, 'p_c_last_name' => 4, 'p_c_email' => 5, 'p_c_phone' => 6, 'email_domain' => 7 } }, format: :json)
      expect(response).to have_http_status(:accepted)
      json_data = JSON.parse(response.body)
      expect(true).to(eq(json_data['success']))
      Account.current.workspace_import&.destroy
    end

    it 'should not succeed when the session is not set' do
      post(:enqueue_job, params: { fields: { 'name' => 0, 'state' => 1, 'description' => 2, 'p_c_first_name' => 3, 'p_c_last_name' => 4, 'p_c_email' => 5, 'p_c_phone' => 6, 'email_domain' => 7 } }, format: :json)
      expect(response).to have_http_status(:bad_request)
      json_data = JSON.parse(response.body)
      expect(false).to(eq(json_data['success']))
    end

    it 'should not succeed when an import is already running' do
      content = Base64.encode64(File.read('spec/fixtures/files/clients_import/client.csv'))
      post(:map_fields, params: { content: content, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'client.csv' }, format: :json)
      allow(controller).to receive(:import_running?).and_return(true)
      post(:enqueue_job, params: { fields: { 'name' => 0, 'state' => 1, 'description' => 2, 'p_c_first_name' => 3, 'p_c_last_name' => 4, 'p_c_email' => 5, 'p_c_phone' => 6, 'email_domain' => 7 } }, format: :json)
      expect(response).to have_http_status(:bad_request)
      json_data = JSON.parse(response.body)
      expect(false).to(eq(json_data['success']))
    end

    it 'should not succeed when an import is already running' do
      content = Base64.encode64(File.read('spec/fixtures/files/clients_import/client.csv'))
      post(:map_fields, params: { content: content, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'client.csv' }, format: :json)
      allow(controller).to receive(:import_running?).and_return(true)
      post(:enqueue_job, params: { fields: { 'name' => 0, 'state' => 1, 'description' => 2, 'p_c_first_name' => 3, 'p_c_last_name' => 4, 'p_c_email' => 5, 'p_c_phone' => 6, 'email_domain' => 7 } }, format: :json)
      expect(response).to have_http_status(:bad_request)
      json_data = JSON.parse(response.body)
      expect(false).to(eq(json_data['success']))
    end

    it 'should not succeed when fields are not mapped' do
      content = Base64.encode64(File.read('spec/fixtures/files/clients_import/client.csv'))
      post(:map_fields, params: { content: content, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'client.csv' }, format: :json)

      # Test with empty fields to trigger fields_mapped? to return false
      post(:enqueue_job, params: { fields: {} }, format: :json)
      expect(response).to have_http_status(:bad_request)
      json_data = JSON.parse(response.body)
      expect(false).to(eq(json_data['success']))
    end

    it 'should not succeed when fields parameter is missing' do
      content = Base64.encode64(File.read('spec/fixtures/files/clients_import/client.csv'))
      post(:map_fields, params: { content: content, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'client.csv' }, format: :json)

      # Test without fields parameter to trigger fields_mapped? to return false
      post(:enqueue_job, params: {}, format: :json)
      expect(response).to have_http_status(:bad_request)
      json_data = JSON.parse(response.body)
      expect(false).to(eq(json_data['success']))
    end

    it 'should handle exceptions during job enqueueing and call cleanup_file' do
      content = Base64.encode64(File.read('spec/fixtures/files/clients_import/client.csv'))
      post(:map_fields, params: { content: content, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'client.csv' }, format: :json)

      # Mock SidekiqWorker.enqueue to raise an exception
      allow(SidekiqWorker).to receive(:enqueue).and_raise(StandardError.new('Enqueue error'))
      allow(Rails.logger).to receive(:error)
      allow(controller).to receive(:cleanup_file)

      post(:enqueue_job, params: { fields: { 'name' => 0, 'state' => 1, 'description' => 2, 'p_c_first_name' => 3, 'p_c_last_name' => 4, 'p_c_email' => 5, 'p_c_phone' => 6, 'email_domain' => 7 } }, format: :json)
      expect(response).to have_http_status(:accepted)
      expect(Rails.logger).to have_received(:error).with(/Error while enqueuing job/)
      expect(controller).to have_received(:cleanup_file)
    end
  end

  describe 'POST #map_fields with storage errors' do
    it 'handles exceptions during file storage' do
      content = Base64.encode64(File.read('spec/fixtures/files/clients_import/client.csv'))

      # Mock CloudAdapter::Storage.store to raise an exception
      allow(CloudAdapter::Storage).to receive(:store).and_raise(StandardError.new('Storage error'))
      allow(Rails.logger).to receive(:error)

      post(:map_fields, params: { content: content, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'client.csv' }, format: :json)
      expect(Rails.logger).to have_received(:error).with(/Error while storing import file/)
    end
  end

  describe 'transform_form_fields method' do
    it 'should skip invisible fields and only include visible fields' do
      # Create form fields with mixed visibility
      visible_field = double('visible_field', name: 'visible_field', label: 'Visible Field', required: true, visible: true)
      invisible_field = double('invisible_field', name: 'invisible_field', label: 'Invisible Field', required: false, visible: false)

      allow(controller).to receive(:workspace_form_fields).and_return([visible_field, invisible_field])

      result = controller.send(:transform_form_fields)

      # Should only include the visible field
      expect(result.length).to eq(1)
      expect(result.first[:name]).to eq('visible_field')
      expect(result.first[:label]).to eq('Visible Field')
      expect(result.first[:required]).to eq(true)
    end

    it 'should handle fields with visible set to false' do
      invisible_field1 = double('invisible_field1', name: 'field1', label: 'Field 1', required: false, visible: false)
      invisible_field2 = double('invisible_field2', name: 'field2', label: 'Field 2', required: true, visible: false)

      allow(controller).to receive(:workspace_form_fields).and_return([invisible_field1, invisible_field2])

      result = controller.send(:transform_form_fields)

      # Should return empty array as no fields are visible
      expect(result).to be_empty
    end

    it 'should handle fields with visible set to non-boolean true values' do
      # Test edge case where visible is not exactly true
      field_with_truthy = double('truthy_field', name: 'truthy_field', label: 'Truthy Field', required: false, visible: 'true')
      field_with_true = double('true_field', name: 'true_field', label: 'True Field', required: false, visible: true)

      allow(controller).to receive(:workspace_form_fields).and_return([field_with_truthy, field_with_true])
      result = controller.send(:transform_form_fields)
      expect(result.length).to eq(2)
    end
  end

  describe 'import_running? method coverage' do
    it 'returns true when import_scoper is present' do
      allow(controller).to receive(:import_scoper).and_return(double('import', present?: true))
      expect(controller.send(:import_running?)).to be_truthy
    end

    it 'returns false when import_scoper is not present' do
      allow(controller).to receive(:import_scoper).and_return(nil)
      expect(controller.send(:import_running?)).to be_falsey
    end
  end

  describe 'NotImplementedError coverage for base class methods' do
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
