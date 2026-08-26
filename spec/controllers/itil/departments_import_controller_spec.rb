# frozen_string_literal: true
require 'spec_helper'

describe Itil::DepartmentsImportController do
  include Itil::ItilModuleHelper
  include DepartmentFieldsHelper
  include DepartmentsTestHelper
  include APIAuthHelper

  setup :activate_authlogic
  let(:account_admin_role) { @account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN) }
  let(:agent_with_account_admin_role) { add_test_agent(@account, { user_roles_attributes: [{role_id: account_admin_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}] }) }

  before_all do
    @account.remove_freshid_key
  end

  context 'Validate import page and file'  do
    before do
      @account.reload
      @account.remove_freshid_key
      @account.disable_msp
      @global_workspace = @account.global_workspace_from_cache.make_current
      allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return(false)
      @account.reload.make_current
      ci_role = @account.roles.find_by(name: 'Account Admin')&.id
      accessible_workspace = @global_workspace
      ws_info = {
        workspace_info: [
          { workspace_id: accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: ci_role }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      allow(controller).to receive(:header_hash).and_return(true)
    end

    it 'should render any import running status' do

      get :csv_import_progress, format: 'json'
      status_json = JSON.parse(response.body)
      expect(response).to be_successful
      expect(status_json['is_import_running']).to be_eql(false)
    end

    it 'should accept file and display fields for mapping' do

      file = Rack::Test::UploadedFile.new('spec/fixtures/files/departments_import/department.csv', 'csv')
      class << file
        attr_reader :tempfile
      end
      post :map_fields, params: { file: file }
      expect(assigns['fields']).to_not be_nil
      expect(assigns['headers']).to_not be_nil
    end

    it 'should accept only csv file format' do

      file = Rack::Test::UploadedFile.new('spec/fixtures/files/image4kb.png', 'image/png')
      class << file
        attr_reader :tempfile
      end
      post :map_fields, params: { file: file }
      expect(flash[:error]).to match("#{I18n.t(:'flash.customers_import.wrong_format')}")
    end

    it 'should redirect to departments page when fields are not mapped' do

      file = Rack::Test::UploadedFile.new('spec/fixtures/files/departments_import/department.csv', 'csv')
      class << file
        attr_reader :tempfile
      end
      post :map_fields, params: { file: file }
      allow(controller).to receive(:fields_mapped?).and_return(false)
      post :import_data, params: { fields: SpecConstants::DEPARTMENT_IMPORT }
      expect(response).to redirect_to '/itil/departments'
    end

    it 'should ask to upload file when file is blank' do

      post :map_fields, params: { file: nil }
      expect(flash[:error]).to match("#{I18n.t(:'flash.customers_import.no_file')}")
    end

    it 'should ask to try again when fields are blank' do

      file = Rack::Test::UploadedFile.new('spec/fixtures/files/departments_import/department.csv', 'csv')
      class << file
        attr_reader :tempfile
      end
      post :map_fields, params: { file: file }
      post :import_data, params: {}
      expect(flash[:error]).to match("#{I18n.t(:'flash.customers_import.failure')}")
    end

    it 'should validate and create the field values' do

      file = Rack::Test::UploadedFile.new('spec/fixtures/files/departments_import/department.csv', 'csv')
      class << file
        attr_reader :tempfile
      end
      post :map_fields, params: { file: file }
      post :import_data, params: { fields: SpecConstants::DEPARTMENT_IMPORT }
      expect(flash[:info]).to match("#{I18n.t(:'flash.import.departments_import_success')}")
    end

    it 'should creates a department with custom field from imported data' do
      cf = create_department_custom_field(label: Faker::Lorem.words(number: 2).join(' '), type: :custom_text)
      file_path = Rails.root.join('spec', 'fixtures', 'files', 'departments_import', "#{Faker::Lorem.word}.csv")
      headers = ['Department Name', 'Description', cf.name]
      dep_name = Faker::Lorem.word
      user_data = [dep_name, dep_name, 'Sample Value']
      CSV.open(file_path, 'w') do |row|
        row << headers
        row << user_data
      end
      file = upload_file(file_path)
      post :map_fields, params: { file: file }
      field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
        trans_key = key.parameterize.underscore
        hash[trans_key] = index.to_s
      end
      Sidekiq::Testing.inline! { post :import_data, params: { fields: field_mapping } }
      created_dept = @account.departments.find_by(name: dep_name)
      expect(created_dept).not_to be_nil
      expect(created_dept.send("#{cf.name}")).to eql('Sample Value')
    ensure
      File.delete(file_path) if file_path && File.exist?(file_path)
    end

    it 'should creates a department with associated domain names from imported data' do
      file_path = Rails.root.join('spec', 'fixtures', 'files', 'departments_import', "#{Faker::Lorem.word}.csv")
      headers = ['Department Name', 'Description', 'Domain Names']
      dep_name = Faker::Lorem.word
      domains = 'gmail.com, google.com'
      user_data = [dep_name, dep_name, domains]
      CSV.open(file_path, 'w') do |row|
        row << headers
        row << user_data
      end
      file = upload_file(file_path)
      post :map_fields, params: { file: file }
      field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
        trans_key = key.parameterize.underscore
        hash[trans_key] = index.to_s
      end
      Sidekiq::Testing.inline! { post :import_data, params: { fields: field_mapping } }
      created_dept = @account.departments.find_by(name: dep_name)
      expect(created_dept).not_to be_nil
      expect(created_dept.domain_names).to eql(domains)
    ensure
      File.delete(file_path) if file_path && File.exist?(file_path)
    end

    it 'should creates a department without associated domain names from imported data' do
      file_path = Rails.root.join('spec', 'fixtures', 'files', 'departments_import', "#{Faker::Lorem.word}.csv")
      headers = ['Department Name', 'Description']
      dep_name = Faker::Lorem.word
      user_data = [dep_name, dep_name]
      CSV.open(file_path, 'w') do |row|
        row << headers
        row << user_data
      end
      file = upload_file(file_path)
      post :map_fields, params: { file: file }
      field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
        trans_key = key.parameterize.underscore
        hash[trans_key] = index.to_s
      end
      Sidekiq::Testing.inline! { post :import_data, params: { fields: field_mapping } }
      created_dept = @account.departments.find_by(name: dep_name)
      expect(created_dept).not_to be_nil
      expect(created_dept.domain_names).to eql('')
    ensure
      File.delete(file_path) if file_path && File.exist?(file_path)
    end

    it 'should update department without nullifying existing domain names from imported data' do
      params = { name: Faker::Lorem.word, domain_names: 'gmail.com, google.com' }
      department = create_itil_department(params)
      file_path = Rails.root.join('spec', 'fixtures', 'files', 'departments_import', "#{Faker::Lorem.word}.csv")
      headers = ['Department Name', 'Description']
      updated_description = 'sample test department description'
      user_data = [department.name, updated_description]
      CSV.open(file_path, 'w') do |row|
        row << headers
        row << user_data
      end
      file = upload_file(file_path)
      post :map_fields, params: { file: file }
      field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
        trans_key = key.parameterize.underscore
        hash[trans_key] = index.to_s
      end
      Sidekiq::Testing.inline! { post :import_data, params: { fields: field_mapping } }
      department = @account.departments.find_by(name: department.name)
      expect(department).not_to be_nil
      expect(department.description).to eql(updated_description)
      expect(department.domain_names).to eql(params[:domain_names])
    ensure
      File.delete(file_path) if file_path && File.exist?(file_path)
    end

    it 'should update department and its associated domain names from imported data' do
      params = { name: Faker::Lorem.word, domain_names: 'gmail.com, google.com' }
      department = create_itil_department(params)
      file_path = Rails.root.join('spec', 'fixtures', 'files', 'departments_import', "#{Faker::Lorem.word}.csv")
      headers = ['Department Name', 'Description', 'Domain Names']
      updated_params = { description: 'sample test department description', domain_names: 'fd.com, fs.com'}
      user_data = [department.name, updated_params[:description], updated_params[:domain_names]]
      CSV.open(file_path, 'w') do |row|
        row << headers
        row << user_data
      end
      file = upload_file(file_path)
      post :map_fields, params: { file: file }
      field_mapping = headers.each_with_object({}).with_index do |(key, hash), index|
        trans_key = key.parameterize.underscore
        hash[trans_key] = index.to_s
      end
      Sidekiq::Testing.inline! { post :import_data, params: { fields: field_mapping } }
      department = @account.departments.find_by(name: department.name)
      expect(department).not_to be_nil
      expect(department.description).to eql(updated_params[:description])
      expect(department.domain_names).to eql(updated_params[:domain_names])
    ensure
      File.delete(file_path) if file_path && File.exist?(file_path)
    end

    def upload_file(file_path)
      file = Rack::Test::UploadedFile.new(file_path, 'csv')
      class << file
        attr_reader :tempfile
      end
      file
    end
  end
end
