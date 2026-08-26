# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe DepartmentsImportController, type: :controller do

  include DepartmentsTestHelper

  before do
    setup
    allow(controller).to receive(:current_account).and_return(current_account)
  end

  let(:admin_data_import_record_started) do
    FactoryBot.build(
      :admin_data_import,
      account: current_account,
      import_type: 'department',
      status: Admin::DataImport::ZEN_IMPORT_STATUS[:started],
      source: Admin::DataImport::IMPORT_TYPE[:departments]
    )
  end

  shared_examples 'sample_csv for account mode' do |expected_fields|
    it 'returns a CSV file with the correct headers' do
      get :sample_csv
      expect(response).to have_http_status(:success)
      expect(response.headers['Content-Type']).to include('text/csv')
      expect(response.body).to include(expected_fields.join(','))
    end
  end

  shared_examples 'import_status response' do |import_running, import_record|
    it "returns the correct import status (import_running: #{import_running})" do
      import_record = import_running ? admin_data_import_record_started : nil
      allow(current_account).to receive(:departments_import).and_return(import_record)
      get :import_status, format: :json
      expect(response).to have_http_status(:success)
      response_body = JSON.parse(response.body)
      expect(response_body).to include('success' => true, 'import_running' => import_running)
    end
  end

  shared_examples 'map_fields for account mode' do |account_mode, file_name|
    it "returns the mapped fields for the import in #{account_mode} mode" do
      content = Base64.encode64(File.read("spec/fixtures/files/departments_import/#{file_name}.csv"))
      post :map_fields, params: { content: content, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'departments.csv' }, format: :json
      expect(response).to have_http_status(:success)
    end
  end

  describe 'GET #sample_csv' do
    context 'for ITSM account mode', account_mode: :itsm do
      include_examples 'sample_csv for account mode', ['Department Name', 'Description', 'Domains', 'Department Head', 'Prime User']
    end

    context 'for MSP account mode', account_mode: :msp do
      include_examples 'sample_csv for account mode', ['Client ID', 'Department Name', 'Description']
    end
  end

  describe 'GET #import_status' do
    context 'when no active import exists' do
      include_examples 'import_status response', false
    end

    context 'when an active import exists' do
      include_examples 'import_status response', true
    end
  end

  describe 'GET #map_fields' do
    context 'for ITSM account mode', account_mode: :itsm do
      include_examples 'map_fields for account mode', :itsm, 'department'
    end

    context 'for MSP account mode', account_mode: :msp do
      include_examples 'map_fields for account mode', :msp, 'department_client'
    end
  end

  describe 'POST #enqueue_job' do
    context 'for MSP account mode', account_mode: :msp do
      context 'when a job is already in progress' do
        it 'does not enqueue a new job and returns an error' do
          allow(current_account).to receive(:departments_import).and_return(admin_data_import_record_started)
          content = Base64.encode64(File.read('spec/fixtures/files/departments_import/department_client.csv'))
          post :map_fields, params: { content: content, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'departments.csv' }, format: :json
          expect(response).to have_http_status(:success)

          post :enqueue_job, params: { fields: { workspace_id: 0, department_name: 1, description: 2 }}, format: :json
          expect(response).to have_http_status(:bad_request)
        end
      end

      context 'when no job is in progress' do
        context 'and the import is successful' do
          it 'enqueues a new job and sends an email' do
            content = Base64.encode64(File.read('spec/fixtures/files/departments_import/department_client.csv'))
            post :map_fields, params: { content: content, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'departments.csv' }, format: :json
            expect(response).to have_http_status(:success)

            post :enqueue_job, params: { fields: { workspace_id: 0, department_name: 1, description: 2 }}, format: :json
            expect(response).to have_http_status(:accepted)
            enqueue_response = JSON.parse(response.body)
            expect(enqueue_response['success']).to be true

            Sidekiq::Testing.inline! do
              Import::ImportDepartment.new.perform(controller.send(:build_import_params))
            end
          end
        end

        context 'and the import fails' do
          it 'import worker with an exception' do
            content = Base64.encode64(File.read('spec/fixtures/files/departments_import/department_client.csv'))
            post :map_fields, params: { content: content, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'departments.csv' }, format: :json
            expect(response).to have_http_status(:success)

            post :enqueue_job, params: { fields: { workspace_id: 0, department_name: 1, description: 2 }}, format: :json
            expect(response).to have_http_status(:accepted)
            enqueue_response = JSON.parse(response.body)
            expect(enqueue_response['success']).to be true

            Sidekiq::Testing.inline! do
              allow_any_instance_of(Import::ImportDepartment).to receive(:mapped_fields_data).and_raise('Test error')
              Import::ImportDepartment.new.perform(controller.send(:build_import_params))
            end
          end

          it 'enqueues a new job and sends an email failure' do
            content = Base64.encode64(File.read('spec/fixtures/files/departments_import/department_client_failure.csv'))
            post :map_fields, params: { content: content, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'department_client_failure.csv' }, format: :json
            expect(response).to have_http_status(:success)

            post :enqueue_job, params: { fields: { workspace_id: 0, department_name: 1, description: 2 }}, format: :json
            expect(response).to have_http_status(:accepted)
            enqueue_response = JSON.parse(response.body)
            expect(enqueue_response['success']).to be true

            Sidekiq::Testing.inline! do
              Import::ImportDepartment.new.perform(controller.send(:build_import_params))
            end
          end

          it 'enqueues a new job and redis_key is absent' do
            content = Base64.encode64(File.read('spec/fixtures/files/departments_import/department_client_failure.csv'))
            post :map_fields, params: { content: content, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'department_client_failure.csv' }, format: :json
            expect(response).to have_http_status(:success)

            post :enqueue_job, params: { fields: { workspace_id: 0, department_name: 1, description: 2 }}, format: :json
            expect(response).to have_http_status(:accepted)
            enqueue_response = JSON.parse(response.body)
            expect(enqueue_response['success']).to be true

            Sidekiq::Testing.inline! do
              params = controller.send(:build_import_params)
              params.delete(:redis_key)
              Import::ImportDepartment.new.perform(params)
            end
          end
        end

        context 'validate redis_last_updated for import status' do
          it 'enqueues a new job and redis_last_updated T-60' do
            allow(Time).to receive(:now).and_return(Time.zone.at(0))
            content = Base64.encode64(File.read('spec/fixtures/files/departments_import/department_client_failure.csv'))
            post :map_fields, params: { content: content, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'department_client_failure.csv' }, format: :json
            expect(response).to have_http_status(:success)

            post :enqueue_job, params: { fields: { workspace_id: 0, department_name: 1, description: 2 }}, format: :json
            expect(response).to have_http_status(:accepted)
            enqueue_response = JSON.parse(response.body)
            expect(enqueue_response['success']).to be true

            Sidekiq::Testing.inline! do
              Import::ImportDepartment.new.perform(controller.send(:build_import_params))
            end
          end

          it 'enqueues a new job and redis_last_updated t.now' do
            fixed_time = Time.now.to_i + 120
            allow(Time).to receive(:now).and_return(Time.zone.at(fixed_time))
            content = Base64.encode64(File.read('spec/fixtures/files/departments_import/department_client_failure.csv'))
            post :map_fields, params: { content: content, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'department_client_failure.csv' }, format: :json
            expect(response).to have_http_status(:success)

            post :enqueue_job, params: { fields: { workspace_id: 0, department_name: 1, description: 2 }}, format: :json
            expect(response).to have_http_status(:accepted)
            enqueue_response = JSON.parse(response.body)
            expect(enqueue_response['success']).to be true

            Sidekiq::Testing.inline! do
              Import::ImportDepartment.new.perform(controller.send(:build_import_params))
            end
          end
        end

        context 'with custom fields and partial import' do
          after do
            @account.department_form_from_cache.custom_fields.each do |field|
              @account.department_form_from_cache.delete_field(field.id)
            end
            @account.clear_department_form_from_cache
          end
          it 'enqueues a new job and sends an email custom fields' do
            create_department_custom_field(label: 'Text', type: :custom_text, required: true)
            create_department_custom_field(label: 'MultiText', type: :custom_paragraph, required: false)
            create_department_custom_field(label: 'Number', type: :custom_number, required: false)
            create_department_custom_field(label: 'Checkbox', type: :custom_checkbox, required: false)
            create_department_custom_field(label: 'Url', type: :custom_url, required: false)
            create_department_custom_field(label: 'PhoneNumber', type: :custom_phone_number, required: false)
            create_department_custom_field(label: 'Date', type: :custom_date_time, required: false)
            choices = []
            (1..2).each do |val|
              (choices << { value: "Choice #{val}", position: val, account_id: @account.id })
            end
            create_department_custom_field(label: 'DropDown', type: :custom_dropdown, custom_field_choices_attributes: choices)
            content = Base64.encode64(File.read('spec/fixtures/files/departments_import/department_client_custom_fields.csv'))
            post :map_fields, params: { content: content, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'department_client_custom_fields.csv' }, format: :json
            expect(response).to have_http_status(:success)
            post :enqueue_job, params: { fields: { workspace_id: 0, department_name: 1, description: 2, cf_sequia_fuga: 3, cf_text: 4, cf_multitext: 5, cf_number: 6, cf_checkbox: 7, cf_url: 8, cf_phonenumber: 9, cf_date: 10, cf_dropdown: 11 } }, format: :json
            expect(response).to have_http_status(:accepted)
            enqueue_response = JSON.parse(response.body)
            expect(enqueue_response['success']).to be true

            Sidekiq::Testing.inline! do
              Import::ImportDepartment.new.perform(controller.send(:build_import_params))
            end
          end
        end
      end
    end

    context 'for ITSM account mode' do
      context 'when no job is in progress' do
        it 'enqueues a new job and sends an email' do
          content = Base64.encode64(File.read('spec/fixtures/files/departments_import/department_client.csv'))
          post :map_fields, params: { content: content, content_updated_at: 1736131595, content_file_size: 255, content_type: 'text/csv', content_file_name: 'departments.csv' }, format: :json
          expect(response).to have_http_status(:success)

          post :enqueue_job, params: { fields: { department_name: 1, description: 2 }}, format: :json
          expect(response).to have_http_status(:accepted)
          enqueue_response = JSON.parse(response.body)
          expect(enqueue_response['success']).to be true

          Sidekiq::Testing.inline! do
            Import::ImportDepartment.new.perform(controller.send(:build_import_params))
          end
        end
      end
    end
  end
end
