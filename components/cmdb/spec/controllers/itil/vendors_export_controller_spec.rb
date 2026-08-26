# frozen_string_literal: true

require_relative '../../spec_helper'

describe Itil::VendorsExportController do
  include Cmdb::VendorFieldsTestHelper
  setup :activate_authlogic

  before_all do
    @module_type = 'vendor'
    Resque.inline = false
  end

  before do
    @account.reload
    @account.vendor_form.destroy if @account.vendor_form
    vendor_form = Itil::VendorForm.new(name: 'Default Vendor Form', fields: vendor_default_fields)
    vendor_form.save!
    login_admin
  end

  it 'should render configure_export partial' do
    get :configure_export, params: { id: @module_type }
    expect(response).to be_successful
    response.should render_template 'itil/vendors/_load_field_for_export'
  end

  describe 'export_csv' do
    it 'should enqueue csv export job' do
      prev_job_count = Sidekiq::Queues.jobs_by_queue['module_export'].count
      params = {
          'data_hash' => [],
          'export_type' => @module_type,
          'export_mode' => 'asset_type',
          'format' => 'csv',
          'exporter_type' => :vendor,
          'export_fields' => { 'name' => 'Name', 'manufacturer' => 'Manufacturer', 'acq_mode' => 'Mode of Procurement', 'depreciation_id' => 'Depreciation Type' }
      }
      post :export_csv, params: params
      msg = I18n.t('export_data.vendor_export.info')
      flash[:info].should =~ /#{msg}/
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].count).to eql(prev_job_count + 1)
    end

    it 'should not enqueue the same csv export job twice' do
      prev_job_count = Sidekiq::Queues.jobs_by_queue['module_export'].count
      params = {
          'data_hash' => [],
          'export_type' => @module_type,
          'exporter_type' => :vendor,
          'format' => 'csv',
          'export_fields' => { 'name' => 'Name', 'manufacturer' => 'Manufacturer', 'acq_mode' => 'Mode of Procurement', 'depreciation_id' => 'Depreciation Type' }
      }
      @agent.make_current
      # Data Export record has to be manipulated to change status from Completed to any other status. So creating Data Export record manually here.
      data_export = DataExport.new(status: DataExport::EXPORT_STATUS[:started], source: DataExport::EXPORT_TYPE[:vendor], user_id: @agent.id, last_error: nil)
      data_export.save
      post :export_csv, params: params
      msg = I18n.t('export_data.vendor_export.already_running')
      session['flash']['flashes']['info'].should =~ /#{msg}/
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].count).to eql(prev_job_count + 1)
      data_export.destroy
    end
  end
end
