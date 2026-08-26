require_relative '../spec_helper'

describe CiExportController do 
  include Cmdb::CmdbTestHelper
  setup :activate_authlogic
  include LookupFieldsHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include Cmdb::VendorHelper

  # @module_type = "ci"
  before_all do
    @module_type = "ci"
    @hardware_ci_type_id = Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:hardware]].id
    Resque.inline = false
    @params = {
        'data_hash': '[]',
        'export_type': @module_type,
        'export_mode': 'asset_type',
        'format': 'csv',
        'ci_type_id': @hardware_ci_type_id,
        'subtree': '1',
        'export_fields': { 'name': 'Display Name', 'ci_type_name': 'Ci Type', 'description': 'Description', 'business_impact': 'Impact', 'used_by': 'Used By', 'department_name': 'Department', 'agent_name': 'Managed By', 'assigned_on': 'Assigned On', 'location_name': 'Location', 'levelfields': { "product_#{@hardware_ci_type}": 'Product', "vendor_#{@hardware_ci_type_id}": 'Vendor', "cost_#{@hardware_ci_type_id}": 'Cost', "warranty_#{@hardware_ci_type_id}": 'Warranty', "acquisition_date_#{@hardware_ci_type_id}": 'Acquition Date', "warranty_expiry_date_#{@hardware_ci_type_id}": 'Warranty Expiry Date', "domain_#{@hardware_ci_type_id}": 'Domain', "asset_state_#{@hardware_ci_type_id}": 'Asset State', "asset_tag_#{@hardware_ci_type_id}": 'Asset Tag', "serial_number_#{@hardware_ci_type_id}": 'Serial Number', "last_audit_date_#{@hardware_ci_type_id}": 'Last Audit'}, 'calculate_depreciation': 'Book Value($)' }
      }
  end

  before do
    allow_any_instance_of(Cmdb::ExportCiRoleValidation).to receive(:valid?).and_return(true)
    @account.reload
    @account.make_current
    login_admin
    User.current.data_exports.of_type(:ci).destroy_all
  end

  it "should render configure_export partial" do
    get :configure_export, params: { id: @module_type }
    expect(response).to be_successful
    response.should render_template "cmdb/items/_configure_export"
  end

  describe "#populate_fields" do
  	it "should Populate Fields for export" do
  		ci_type = @account.ci_types.hardware
  		get :populate_fields, :format => 'html', params: { :ci_type_id => ci_type.id }
  		expect(response).to be_successful
  		response.should render_template "cmdb/items/_load_fields_for_export"
  		@account.ci_type_fields.includes(:nested_fields).where({:ci_type_id => ["#{ci_type}"], :deleted => false}).order("ci_type_id, position").each do |fields|
  			response.body.should =~ /#{fields.label}/
  		end
  	end

    it "should populate workspace field for multi workspace mode" do
      begin
        allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
        ci_type = @account.ci_types.hardware
        get :populate_fields, format: 'html', ci_type_id: ci_type.id
        expect(response).to be_successful
        response.should render_template "cmdb/items/_load_fields_for_export"
      end
    end

    it "should Populate Fields for export with eol field" do
      ci_type = @account.ci_types.hardware
      get :populate_fields, format: 'html', ci_type_id: ci_type.id
      expect(response).to be_successful
      response.should render_template "cmdb/items/_load_fields_for_export"
    end

    it "should Populate Fields for export - for no ci type_id" do
      get :populate_fields, :format => 'html', params: { :ci_type_id => "" }
      expect(response).to be_successful
      response.should render_template "cmdb/items/_load_fields_for_export"
    end
  end

  describe '#Assets Lookup Field' do
    before(:each) do
      @module = 'asset'
      @account.enable_itam_asset_custom_lookup!
      @lf_ci_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      @lf_field_type = 'custom_lookup'
      @lf_col_type = 'lookup'
      create_locations_for_lookup_fields
      @hardware = @account.ci_types.hardware
      @product = create_itil_product(ci_type_id: @hardware.id, status: 1)
      @vendor = create_itil_vendor(@product.id)
    end

    it 'should create export with lookup fields' do
      @custom_field = create_ci_type_field({name: 'lf_custom_field', ci_type_id: "#{@hardware.id}", col_type: 'dropdown', field_type: 'custom_lookup', table_name: 'cmdb_ci_level_0_fields', column_name: 'lf_bigint_ci_01', field_options: {"data_source": '3', "conditions": []}, required: true})
      custom_field_value_for_asset = 1
      create_config_item(ci_type_id: @hardware.id, level_field_attributes: ({ "product_#{@hardware.id}": @product.id, "vendor_#{@hardware.id}": @vendor.id, "#{@custom_field.name}": custom_field_value_for_asset}))
      Sidekiq::Testing.inline! do
        export_params = {
        'data_hash': '[]',
        'export_type': @module_type,
        'export_mode': 'asset_type',
        'format': 'csv',
        'ci_type_id': @hardware_ci_type_id,
        'subtree': '1',
        'export_fields': { 'name': 'Display Name', 'ci_type_name': 'Ci Type', 'description': 'Description', 'business_impact': 'Impact', 'used_by': 'Used By', 'department_name': 'Department', 'agent_name': 'Managed By', 'assigned_on': 'Assigned On', 'location_name': 'Location', 'levelfields': { "product_#{@hardware.id}": 'Product', "vendor_#{@hardware_ci_type_id}": 'Vendor', "cost_#{@hardware_ci_type_id}": 'Cost', "warranty_#{@hardware_ci_type_id}": 'Warranty', "acquisition_date_#{@hardware.id}": 'Acquition Date', "warranty_expiry_date_#{@hardware.id}": 'Warranty Expiry Date', "domain_#{@hardware.id}": 'Domain', "asset_state_#{@hardware.id}": 'Asset State', "asset_tag_#{@hardware.id}": 'Asset Tag', "serial_number_#{@hardware.id}": 'Serial Number', "last_audit_date_#{@hardware.id}": 'Last Audit' , "#{@custom_field.name}": "#{@custom_field.label}"}}
        }
        expect_any_instance_of(DataExport).to_not receive(:failure!)
        post :export_csv, params: export_params
      end
      Sidekiq::Testing.server_middleware.clear
    end

    it 'should create export with bo lookup fields' do
      bo_id = 2
      bo_ds = "bo_#{bo_id}"
      custom_bo_field = create_ci_type_field({ci_type_id: "#{@hardware.id}", col_type: 'dropdown', field_type: 'custom_lookup', table_name: 'cmdb_ci_level_0_fields', column_name: 'lf_bigint_ci_01', field_options: {"data_source": bo_ds, "bo_id": bo_id, "conditions": []}, required: false})
      create_config_item(ci_type_id: @hardware.id, level_field_attributes: ({ "product_#{@hardware.id}": @product.id, "vendor_#{@hardware.id}": @vendor.id, "#{custom_bo_field.name}": bo_id}))
      Sidekiq::Testing.inline! do
        export_params = {
        'data_hash': '[]',
        'export_type': @module_type,
        'export_mode': 'asset_type',
        'format': 'csv',
        'ci_type_id': @hardware_ci_type_id,
        'subtree': '1',
        'export_fields': { 'name': 'Display Name', 'ci_type_name': 'Ci Type', 'description': 'Description', 'business_impact': 'Impact', 'used_by': 'Used By', 'department_name': 'Department', 'agent_name': 'Managed By', 'assigned_on': 'Assigned On', 'location_name': 'Location', 'levelfields': { "product_#{@hardware.id}": 'Product', "vendor_#{@hardware_ci_type_id}": 'Vendor', "cost_#{@hardware_ci_type_id}": 'Cost', "warranty_#{@hardware_ci_type_id}": 'Warranty', "acquisition_date_#{@hardware.id}": 'Acquition Date', "warranty_expiry_date_#{@hardware.id}": 'Warranty Expiry Date', "domain_#{@hardware.id}": 'Domain', "asset_state_#{@hardware.id}": 'Asset State', "asset_tag_#{@hardware.id}": 'Asset Tag', "serial_number_#{@hardware.id}": 'Serial Number', "last_audit_date_#{@hardware.id}": 'Last Audit' , "#{custom_bo_field.name}": "#{custom_bo_field.label}"}}
        }
        expect_any_instance_of(DataExport).to_not receive(:failure!)
        post :export_csv, params: export_params
      end
    ensure
      Sidekiq::Testing.server_middleware.clear
    end
  end

  describe "#export CSV" do 
    it "should enqueue csv export job" do
      Sidekiq::Testing.fake! do
        prev_job_count = Sidekiq::Queues.jobs_by_queue['module_export'].count
        post :export_csv, params: @params
        msg = I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type("export_data.ci_export.info"))
        flash[:info].should =~ /#{msg}/
        expect(Sidekiq::Queues.jobs_by_queue['module_export'].count).to eql(prev_job_count + 1)
      end
    end

    it "should enqueue csv export job with no ci type id" do
      Sidekiq::Testing.fake! do
        prev_job_count = Sidekiq::Queues.jobs_by_queue['module_export'].count
        @params['ci_type_id'] = ''
        post :export_csv, params: @params
        msg = I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type("export_data.ci_export.info"))
        flash[:info].should =~ /#{msg}/
        expect(Sidekiq::Queues.jobs_by_queue['module_export'].count).to eql(prev_job_count + 1)
      end
    end

    it "should enqueue csv export job" do
      Sidekiq::Testing.fake! do
        prev_job_count = Sidekiq::Queues.jobs_by_queue['module_export'].count
        post :export_csv, params: @params
        msg = I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type("export_data.ci_export.info"))
        flash[:info].should =~ /#{msg}/
        expect(Sidekiq::Queues.jobs_by_queue['module_export'].count).to eql(prev_job_count + 1)
      end
    end

    it "should not enqueue CSV export job when already three exports are running" do
      Sidekiq::Testing.fake! do
        3.times do
          ci_export = Account.current.data_exports.new(
            source: DataExport::EXPORT_TYPE[@module_type.to_sym],
            user_id: User.current.try(:id),
            status: DataExport::EXPORT_STATUS[:started]
          )
          ci_export.save!
        end
        prev_job_count = Sidekiq::Queues.jobs_by_queue['module_export'].count
        post :export_csv, params: @params
        expect(Sidekiq::Queues.jobs_by_queue['module_export'].count).to be(prev_job_count)
      end
    end

    it "should not enqueue csv export job when exception is raised during export creation" do
      Sidekiq::Testing.fake! do
        allow_any_instance_of(DataExport).to receive(:save!).and_raise(StandardError)
        prev_job_count = Sidekiq::Queues.jobs_by_queue['module_export'].count
        post :export_csv, params: @params
        expect(Sidekiq::Queues.jobs_by_queue['module_export'].count).to be(prev_job_count)
      end
    end

    #dataexport simulate entry
	  it "should not enqueue the same csv export job twice" do
      Sidekiq::Testing.fake! do
        prev_job_count = Sidekiq::Queues.jobs_by_queue['module_export'].count
        @agent.make_current
        # Data Export record has to be manipulated to change status from Completed to any other status. So creating Data Export record manually here.
        data_export = DataExport.new(status: DataExport::EXPORT_STATUS[:started], source: DataExport::EXPORT_TYPE[:ci], user_id: @agent.id, last_error: nil)
	      data_export.save
	      post :export_csv, params: @params
        msg = I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type("export_data.ci_export.already_running"))
	      session["flash"]["flashes"]["info"].should =~ /#{msg}/
        expect(Sidekiq::Queues.jobs_by_queue['module_export'].count).to eql(prev_job_count + 1)
	      data_export.destroy
      end
	  end

    it "should not proceed with export if asset export record is not found" do
      Sidekiq::Testing.inline! do
        allow_any_instance_of(DataExport.const_get(:ActiveRecord_Associations_CollectionProxy)).to receive(:find_by).and_return(nil)
        expect(Rails.logger).to receive(:error).at_least(:once)
        post :export_csv, params: @params
      end
    end

    it "should update last_error when error is raised" do
      Sidekiq::Testing.inline! do
        allow_any_instance_of(Asset::CiExporter).to receive(:batch_process).and_raise(StandardError)
        post :export_csv, params: @params
      end
      expect(User.current.data_exports.of_type(:ci).last.last_error).not_to be_nil
      expect(User.current.data_exports.of_type(:ci).last.status).to be(DataExport::EXPORT_STATUS[:started])
    end

    # export restart case
    # To-do: Need to remove these cases once Sidekiq-Pro is updated to version 5.2
    it "should start export when restart is less than restart_limit" do
      current_user = User.current
      Sidekiq::Testing.server_middleware do |chain|
        @agent.make_current
        @account.reload
        @account.make_current
        filter_param = [{ "condition" => "workspace_id", "operator" => "is_in", "value" => "2" }]
        @params['data_hash'] = ActiveSupport::JSON.encode(filter_param)
        chain.add Middleware::Sidekiq::Server::BeforePerform
        chain.add Middleware::Sidekiq::Server::LimitRestart
        allow_any_instance_of(User).to receive(:make_current).and_return(current_user)
        post :export_csv, params: @params
      end
      msg = I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type("export_data.ci_export.info"))
      flash[:info].should =~ /#{msg}/
      expect(current_user.data_exports.of_type(:ci).last.status).to be(DataExport::EXPORT_STATUS[:started])
      ensure
        Sidekiq::Testing.server_middleware.clear
    end

    it "should terminate export when restart is greater than restart_limit" do
      current_user = User.current
      Sidekiq::Testing.server_middleware do |chain|
        chain.add Middleware::Sidekiq::Server::BeforePerform
        chain.add Middleware::Sidekiq::Server::LimitRestart
        allow_any_instance_of(Middleware::Sidekiq::Server::LimitRestart).to receive(:restart_count).and_return(6)
        post :export_csv, params: @params
        expect(current_user.data_exports.of_type(:ci).last.status).to be(DataExport::EXPORT_STATUS[:started])
      end
      ensure
        Sidekiq::Testing.server_middleware.clear
    end

    it 'should terminate the job if older than termination period' do
      @data_export = Account.current.data_exports.of_type(:ci).last
      expect { |b| Asset::CiExportWorker.new.call(BaseWorker, { 'args' => [{export_id: @data_export.id}], 'termination_period' => 0, 'enqueued_at' => 1.month.ago.to_i }, :default, &b) }.to raise_exception
    end

    it 'should not enqueue csv export job when user has insufficient workspace privilege' do
      allow_any_instance_of(Cmdb::ExportCiRoleValidation).to receive(:valid?).and_return(false)
      post :export_csv, params: @params
      msg = 'CI export failed due to insufficient privilege.'
      flash[:info].should =~ /#{msg}/
    end

    it "should complete export when export_mode is current_view and workspace filter is present" do
      Sidekiq::Testing.inline! do
        filter_param = [{ "condition" => "workspace_id", "operator" => "is_in", "value" => "2" }]
        @params['data_hash'] = ActiveSupport::JSON.encode(filter_param)
        @params['export_mode'] = 'current_view'
        post :export_csv, params: @params
        msg = I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type("export_data.ci_export.info"))
        flash[:info].should =~ /#{msg}/
      end
      ensure
        Sidekiq::Testing.server_middleware.clear
    end

    it 'should export all_assets view with no filters applied' do
      Sidekiq::Testing.inline! do
        export_params = {
         'data_hash': '[]',
         'export_type': 'ci',
         'export_mode': 'current_view',
         'filter_view_metadata': {view_id: 'all_assets', view_name: 'All Assets', is_additional_filter_applied: false}.to_json,
         'format': 'csv',
         'ci_type_id': '',
         'subtree': '1',
         'export_fields': { 'name': 'Display Name', 'ci_type_name': 'Ci Type', 'description': 'Description', 'business_impact': 'Impact', 'used_by': 'Used By', 'department_name': 'Department', 'agent_name': 'Managed By', 'assigned_on': 'Assigned On', 'location_name': 'Location' }
        }
        expect_any_instance_of(DataExport).to_not receive(:failure!)
        post :export_csv, params: export_params
      end
    ensure
      Sidekiq::Testing.server_middleware.clear
    end

    it 'should export all_assets view with filters other than workspace filter are applied' do
      Sidekiq::Testing.inline! do
        export_params = {
           'data_hash': ActiveSupport::JSON.encode([{ 'condition' => 'department_id', 'operator' => 'is_in', 'value' => '-1' }]),
           'export_type': 'ci',
           'export_mode': 'current_view',
           'filter_view_metadata': {view_id: 'all_assets', view_name: 'All Assets', is_additional_filter_applied: true}.to_json,
           'format': 'csv',
           'ci_type_id': '',
           'subtree': '1',
           'export_fields': { 'name': 'Display Name', 'ci_type_name': 'Ci Type', 'description': 'Description', 'business_impact': 'Impact', 'used_by': 'Used By', 'department_name': 'Department', 'agent_name': 'Managed By', 'assigned_on': 'Assigned On', 'location_name': 'Location' }
        }
        expect_any_instance_of(DataExport).to_not receive(:failure!)
        post :export_csv, params: export_params
      end
    ensure
      Sidekiq::Testing.server_middleware.clear
    end

    it "should complete export when export_mode is current_view and workspace filter is missing" do
      Sidekiq::Testing.inline! do
        allow_any_instance_of(Cmdb::ExportCiRoleValidation).to receive(:privileged_ws_ids).and_return([2])
        @params['export_mode'] = 'current_view'
        @params['data_hash'] = ''
        post :export_csv, params: @params
        msg = I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type("export_data.ci_export.info"))
        flash[:info].should =~ /#{msg}/
      end
      ensure
        Sidekiq::Testing.server_middleware.clear
    end
  end

  it_should_behave_like :ExportController

end
