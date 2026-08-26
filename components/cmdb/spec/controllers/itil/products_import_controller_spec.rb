# frozen_string_literal: false

require_relative '../../spec_helper'

describe Itil::ProductsImportController do
  include Cmdb::CmdbTestHelper
  include Cmdb::RedisClearHelper

  setup :activate_authlogic

  before do
    remove_total_asset_key(@account)
    @account.reload
    login_admin
  end

  let(:hardware) { create_config_item(ci_type_id: @account.ci_types.hardware) }
  let(:hardware_ci) { @account.ci_types.hardware }
  let(:csv_headers) { ['Name', 'Manufacturer', 'Mode of Procurement', 'Depreciation Type'] }
  let(:csv_file_name) { 'products_import.csv' }
  let(:temp_directory) { './spec/fixtures/files' }
  let(:csv_file_location) { "#{temp_directory}/#{csv_file_name}" }
  let(:file_obj) { ActionDispatch::Http::UploadedFile.new({filename: csv_file_name, tempfile: File.new(csv_file_location)}) }

  describe '#show_import' do

    it 'should generate CSV from the items list when there is no Import running' do
      @account.products_import.try(:destroy)
      get :show_import, format: 'html'
      expect(response).to be_successful
      expect(response).to render_template(partial: 'itil/products_import/_new_import')
    end

    it 'should render status page when import is in progress' do
      @account.create_products_import
      get :show_import, format: 'html'
      expect(response).to be_successful
      expect(response).to render_template(partial: 'itil/products_import/_status_page')
    end
  end

  describe '#create' do

    after(:each) do
      File.delete(csv_file_location) if File.exist?(csv_file_location)
    end

    it 'should not create a New Import without csv file' do
      post :create, format: 'html', params: { product: { ci_type_id: "#{hardware_ci.id}" }, commit: 'Import', type: 'products' }
      expect(response).not_to be_successful
      expect(response.body).to match(I18n.t(:'cmdb.import.flash.no_file'))
    end

    it 'should show invalid file error on empty csv file' do
      create_csv_file(csv_file_location, [], [])
      post :create, format: 'html', params: { product: { ci_type_id: "#{hardware_ci.id}" }, commit: 'Import', type: 'products', file: file_obj }
      expect(response).not_to be_successful
      expect(response.body).to match(I18n.t(:'cmdb.import.flash.empty_file'))
    end

    it 'should show flash error when file path/name is missing' do
      csv_values = [ ['Product_1', 'Dell', 3, ''], ['Product_4', 'Dell', 3, ''] ]
      create_csv_file(csv_file_location, csv_headers, csv_values)
      post :create, format: 'html', params: { product: { ci_type_id: "#{hardware_ci.id}"}, commit: 'Import', type: 'products', file: file_obj }
      session['products_import'][:file_path] = nil
      post :create, format: 'html', params: { product: { ci_type_id: "#{hardware_ci.id}"}, commit: 'Import', type: 'products' }
      expect(response).not_to be_successful
      expect(session['products_import']).to be_nil
      expect(response.body).to match(I18n.t(:'cmdb.import.flash.failure'))
    end

    it 'should show error if the file invalid format' do
      file = ActionDispatch::Http::UploadedFile.new({filename: 'invalid_import_format.csv', tempfile: File.new("#{temp_directory}/invalid_import_format.csv")})
      post :create, format: 'html', params: { product: { ci_type_id: "#{hardware_ci.id}"}, commit: 'Import', type: 'items', file: file }
      expect(response).not_to be_successful
      expect(response.body).to match(I18n.t(:'cmdb.import.flash.wrong_format'))
    end

    it 'should create a New Item Import' do
      csv_values = [['Product_1', 'Dell', 3, ''], ['Product_4', 'Dell', 3, '']]
      create_csv_file(csv_file_location, csv_headers, csv_values)
      prev_job_count = Sidekiq::Queues.jobs_by_queue['app_import'].count
      post :create, format: 'html', params: { product: { ci_type_id: "#{hardware_ci.id}" }, commit: 'Import', type: 'products', file: file_obj }
      expect(response).to be_successful
      expect(response).to render_template(partial: 'itil/products_import/_map_fields')
      post :create, format: 'html', params: { product: { ci_type_id: "#{hardware_ci.id}" }, commit: 'Import', type: 'products', date_format: '1', fields: { '0' => '0', '1' => '', '2' => '', '3' => '', '4' => '', '5' => '', '6' => '' },
           level_field_attributes: { :"product_#{hardware_ci.id}" => '0', :"asset_state_#{hardware_ci.id}" => "#{rand(1..5)}"} }
      expect(response).to render_template(partial: 'itil/products_import/_status_page')
      expect(Sidekiq::Queues.jobs_by_queue['app_import'].count).to eql(prev_job_count + 1)
      expect(@account.products_import).not_to be_nil
      get :status_message, format: 'json'
      expect(response).to be_successful
      expect(response.body).to match(/true/)
    end

    it 'should show invalid headers error on csv file contains invalid headers' do
      modified_headers = csv_headers
      modified_headers[0] = ''
      csv_values = [['Product_1', 'Dell', 3, ''], ['Product_4', 'Dell', 3, '']]
      create_csv_file(csv_file_location, modified_headers, csv_values)
      post :create, format: 'html', params: { product: { ci_type_id: "#{hardware_ci.id}" }, commit: 'Import', type: 'products', file: file_obj }
      expect(response).not_to be_successful
      expect(response.body).to match(I18n.t(:'cmdb.import.flash.file_header_error'))
    end

    it 'should show file has no data if file contains only headers' do
      CSV.open(csv_file_location, 'w') do |csv|
        csv << csv_headers
      end
      post :create, format: 'html', params: { product: { ci_type_id: "#{hardware_ci.id}" }, commit: 'Import', type: 'products', file: file_obj }
      expect(response).not_to be_successful
      expect(response.body).to match(I18n.t(:'cmdb.import.flash.file_has_no_record'))
    end
  end

  describe '#download_csv' do
    it 'should able to download sample csv' do
      sample_csv = CSVBridge.generate do |csv|
        headers = []
        Cmdb::CmdbConstants::PRODUCT_DEFAULT_FIELDS.values.each { |field, _| headers << field[:label] }
        csv << headers
      end
      get :download_csv, format: 'html'
      expect(response).to be_successful
      response.body.should eql sample_csv
    end
  end

  describe '#status_message' do
    it 'should render json about the status of import' do
      get :status_message, format: 'json'
      expect(response).to be_successful
      json_response = JSON.parse(response.body)
      expect(json_response).not_to be_nil
      expect(json_response['status']).not_to be_nil
      expect(json_response['import_status'].try(:[], 'total')).not_to be_nil
    end
  end
end
