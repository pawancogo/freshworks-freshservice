require_relative '../../spec_helper'

describe Cmdb::ItemsImportController do
  include Itil::BoLegoHelper
  include Cmdb::CmdbTestHelper
	include RolesHelper
	include GroupHelper
	include Cmdb::ProductHelper
	include Cmdb::RedisClearHelper
	include WorkspacesHelper
	include WorkspaceHelper

	setup :activate_authlogic

	before do
		remove_total_asset_key(@account)
		@account.make_current
		@account.reload
		login_admin 
	end

	let(:hardware) { create_config_item(:ci_type_id => @account.ci_types.hardware) }
	let(:hardware_ci) { @account.ci_types.hardware }
	let(:csv_headers) { ['Name', 'Impact', 'Department', 'Used By', 'Managed By', 'Assigned On', 'Location', 'Description', 'Asset tag', 'Usage type', 'Product', 'Vendor', 'Cost', 'Warranty', 'Acquisition Date', 'Warranty Expiry Date', 'Domain', 'Asset State', 'Last Audit Date', 'Serial Number', 'OS', 'OS Version', 'OS Service Pack', 'Memory(GB)', 'Disk Space(GB)', 'CPU Speed(GHz)', 'CPU Core Count', 'MAC Address', 'UUID', 'Hostname'] }
	let(:csv_headers_with_eol) { ['Name', 'Impact', 'Department', 'Used By', 'Managed By', 'Assigned On', 'Location', 'Description', 'Asset tag', 'Usage type', 'End of life', 'Product', 'Vendor', 'Cost', 'Warranty', 'Acquisition Date', 'Warranty Expiry Date', 'Domain', 'Asset State', 'Last Audit Date', 'Serial Number', 'OS', 'OS Version', 'OS Service Pack', 'Memory(GB)', 'Disk Space(GB)', 'CPU Speed(GHz)', 'CPU Core Count', 'MAC Address', 'UUID', 'Hostname'] }
	let(:csv_headers_with_lookup) { ['Name', 'Impact', 'Department', 'Used By', 'Managed By', 'Assigned On', 'Location', 'Description', 'Asset tag', 'Usage type', 'Product', 'Vendor', 'Cost', 'Warranty', 'Acquisition Date', 'Warranty Expiry Date', 'Domain', 'Asset State', 'Last Audit Date', 'Serial Number', 'OS', 'OS Version', 'OS Service Pack', 'Memory(GB)', 'Disk Space(GB)', 'CPU Speed(GHz)', 'CPU Core Count', 'MAC Address', 'UUID', 'Hostname', 'LocationLookup'] }

	let(:csv_file_name) { "items_import.csv" }
	let(:temp_directory) { "./spec/fixtures/files" }
	let(:csv_file_location) { "#{temp_directory}/#{csv_file_name}" }
	let(:file_obj) { ActionDispatch::Http::UploadedFile.new({:filename => csv_file_name,:tempfile => File.new(csv_file_location)}) }

	describe "#show_import" do
    before do
      @account.reload
    end

		it "should generate CSV from the items list when there is no Import running" do
			@account.reload.config_items_import.try(:destroy)
			get :show_import, :format => 'html'
			expect(response).to be_successful
			expect(response).to render_template(:partial => "cmdb/items_import/_new_import")
		end

		it "should render status page when import is in progress" do
			item_name = "Sample-CI-1"
			destroy_all_ci_by_name(item_name)
			csv_values = [[item_name,"low","","","","","","",item_name,"","Dell Latitude i7","","","","","","","In Use","",item_name,"","","","","","","","","",item_name]]
			create_csv_file(csv_file_location, csv_headers, csv_values)
			post :create, :format => 'html', params: { :cmdb_config_item => { :ci_type_id => "#{hardware_ci.id}"}, :commit => "Import", :type => "items", :file => file_obj }
			post :create, :format => 'html', params: { :cmdb_config_item => { :ci_type_id => "#{hardware_ci.id}", :match_by_field => "serial_number" }, :commit => "Import", :date_format => "1", :fields => {"0"=>"0", "1"=>"1", "2"=>"2", "3"=>"3", "4"=>"4", "5"=>"5", "6"=>"6", "7"=>"7", "8"=>"8", "9"=>"9"},
		 		:level_field_attributes => { :"product_#{hardware_ci.id}" => "0", :"asset_state_#{hardware_ci.id}" => "#{rand(1..5)}","vendor_#{hardware_ci.id}"=>"11", "cost_#{hardware_ci.id}"=>"12", "warranty_#{hardware_ci.id}"=>"13", "acquisition_date_#{hardware_ci.id}"=>"14", "warranty_expiry_date_#{hardware_ci.id}"=>"15", "domain_#{hardware_ci.id}"=>"16", "serial_number_#{hardware_ci.id}"=>"19", "last_audit_date_#{hardware_ci.id}"=>"18" } }
		 	expect(response).to be_successful
		 	get :show_import, :format => 'html'
		 	expect(response).to be_successful
		 	expect(response).to render_template(:partial => "cmdb/items_import/_status_page")
		end
	end

	describe "#match_records_by" do
		before do
			@account.reload
    end

		it "should show corresponding uniqueness fields for non-hardware and non-aws ci types" do
			get :match_records_by, :format => 'html', params: { :ci_type_id => @account.ci_types.where("name not like '%hardware%' and name not like '%aws%' and ancestry is null").sample.id }
			expect(response).to be_successful
			expect(response).to render_template(:partial => "cmdb/items_import/_match_by_field")
			expect(response.body).to match(/#{I18n.t('cmdb.import.asset_tag')}/)
			expect(response.body).to match(/#{I18n.t('ci_type_fields.default_name')}/)
			expect(response.body).not_to match(/#{I18n.t('cmdb.import.serial_number')}/)
		end

		it "should show corresponding uniqueness fields for hardware ci type" do
			get :match_records_by, :format => 'html', params: { :ci_type_id => @account.ci_types.hardware.id }
			expect(response).to be_successful
			expect(response).to render_template(:partial => "cmdb/items_import/_match_by_field")
			expect(response.body).to match(/#{I18n.t('cmdb.import.asset_tag')}/)
			expect(response.body).to match(/#{I18n.t('ci_type_fields.default_name')}/)
			expect(response.body).to match(/#{I18n.t('cmdb.import.serial_number')}/)
		end

		it "should not show uniqueness fields for aws ci type" do
			allow_any_instance_of(Cmdb::CiType).to receive(:is_aws?).and_return(true)
			aws_ci_types = @account.ci_types.where("name like '%aws%'").where.not(
				name: %w[default_compute_aws_vm_1 default_compute_aws_node_1]
			)
			get :match_records_by, format: 'html', params: { ci_type_id: aws_ci_types.sample.id }
			expect(response).to be_successful
			expect(response).to render_template(:partial => "cmdb/items_import/_match_by_field")
			expect(response.body).not_to match(/#{I18n.t('cmdb.import.asset_tag')}/)
			expect(response.body).not_to match(/#{I18n.t('cmdb.import.serial_number')}/)
		end

	end

	describe "#create" do

		before do
			@account.reload
			File.delete(csv_file_location) if File.exist?(csv_file_location)
			@account.config_items_import.try(:destroy)
    end

		after(:each) do
			File.delete(csv_file_location) if File.exist?(csv_file_location)
		end

		it "should not create a New Import without csv file" do
			post :create, :format => 'html', params: { :cmdb_config_item => { :ci_type_id => "#{hardware_ci.id}" }, :commit => "Import", :type => "items" }
			expect(response).not_to be_successful
			expect(response.body).to match(I18n.t(:'cmdb.import.flash.no_file'))
		end

		it "should show invalid file error on empty csv file" do
			allow_any_instance_of(Cmdb::ItemsImportController).to receive(:get_others_hash_key).and_return(nil)
			create_csv_file(csv_file_location,[],[])
			post :create, :format => 'html', params: { :cmdb_config_item => { :ci_type_id => "#{hardware_ci.id}" }, :commit => "Import", :type => "items", :file => file_obj }
			expect(response).not_to be_successful
			expect(response.body).to match(I18n.t(:'cmdb.import.flash.empty_file'))
		end

		it "should show invalid headers error on csv file contains invalid headers" do 
			item_name = "Sample-Hardware-CI"
			modified_headers = csv_headers
			modified_headers[0] = ""
			csv_values = [[item_name,"low","","","","","","",item_name,"","Dell Latitude i7","","","","","","","In Use","",item_name,"","","","","","","","","",item_name]]
			create_csv_file(csv_file_location, modified_headers, csv_values)
			post :create, :format => 'html', params: { :cmdb_config_item => { :ci_type_id => "#{hardware_ci.id}" }, :commit => "Import", :type => "items", :file => file_obj }
			expect(response).not_to be_successful
			expect(response.body).to match(I18n.t(:'cmdb.import.flash.file_header_error'))
		end

		it "should show error if file have more records" do
			item_name = "Sample-Hardware-CI"
			csv_values = []
			random_string = Faker::Lorem.sentence(word_count: 100)
			tmp_arr = ["#{item_name}","low","#{random_string}","#{random_string}","#{random_string}","#{random_string}","#{random_string}","#{random_string}",item_name,"#{random_string}","Dell Latitude i7","#{random_string}","#{random_string}","#{random_string}","#{random_string}","#{random_string}","#{random_string}","In Use","",item_name,"#{random_string}","#{random_string}","#{random_string}","#{random_string}","#{random_string}","#{random_string}","#{random_string}","#{random_string}","#{random_string}",item_name]
			(1..1002).each { |i| csv_values << tmp_arr}
			create_csv_file(csv_file_location, csv_headers, csv_values)
			post :create, :format => 'html', params: { :cmdb_config_item => { :ci_type_id => "#{hardware_ci.id}"}, :commit => "Import", :type => "items", :file => file_obj }
			expect(response).not_to be_successful
			expect(response.body).to match(I18n.t(:'cmdb.import.flash.file_size_greater'))
		end

		it "should show error if the file invalid format" do
			file = ActionDispatch::Http::UploadedFile.new({:filename => "invalid_import_format.csv",:tempfile => File.new("#{temp_directory}/invalid_import_format.csv")})
			post :create, :format => 'html', params: { :cmdb_config_item => { :ci_type_id => "#{hardware_ci.id}"}, :commit => "Import", :type => "items", :file => file }
			expect(response).not_to be_successful
			expect(response.body).to match(I18n.t(:'cmdb.import.flash.wrong_format'))
		end

		it "should render map_fields when a csv file is given" do
			item_name = "Sample-Hardware-CI"
			destroy_all_ci_by_name(item_name)
			csv_values = [[item_name,"low","","","","","","",item_name,"","Dell Latitude i7","","","","","","","In Use","",item_name,"","","","","","","","","",item_name]]
			create_csv_file(csv_file_location, csv_headers, csv_values)
			post :create, :format => 'html', params: { :cmdb_config_item => { :ci_type_id => "#{hardware_ci.id}"}, :commit => "Import", :type => "items", :file => file_obj }
			expect(response).to be_successful
			expect(response).to render_template(:partial => "cmdb/items_import/_map_fields")
		end

		it "should show flash error and redirects to all assets when file path/name missing case" do
			item_name = "Sample-Hardware-CI"
			destroy_all_ci_by_name(item_name)
			csv_values = [[item_name,"low","","","","","","",item_name,"","Dell Latitude i7","","","","","","","In Use","",item_name,"","","","","","","","","",item_name]]
			create_csv_file(csv_file_location, csv_headers, csv_values)
			post :create, :format => 'html', params: { :cmdb_config_item => { :ci_type_id => "#{hardware_ci.id}"}, :commit => "Import", :type => "items", :file => file_obj }
			session["items_import"][:file_path] = nil
			post :create, :format => 'html', params: { :cmdb_config_item => { :ci_type_id => "#{hardware_ci.id}"}, :commit => "Import", :type => "items" }
			expect(response).not_to be_successful
			expect(session["items_import"]).to be_nil
			expect(response.body).to match(I18n.t(:'cmdb.import.flash.failure')) 
		end

		it "should create a New Item Import" do
			item_name = "Sample-Hardware-CI"
			destroy_all_ci_by_name(item_name)
			csv_values = [[item_name,"low","","","","","","",item_name,"","Dell Latitude i7","","","","","","","In Use","",item_name,"","","","","","","","","",item_name]]
			create_csv_file(csv_file_location, csv_headers, csv_values)
			prev_job_count = Sidekiq::Queues.jobs_by_queue['app_import'].count
			post :create, :format => 'html', params: { :cmdb_config_item => { :ci_type_id => "#{hardware_ci.id}" }, :commit => "Import", :type => "items", :file => file_obj }
			expect(response).to be_successful
			expect(response).to render_template(:partial => "cmdb/items_import/_map_fields")
			post :create, :format => 'html', params: { :cmdb_config_item => { :ci_type_id => "#{hardware_ci.id}" }, :commit => "Import", :date_format => "1", :fields => { "0" => "0", "1" => "", "2" => "", "3" => "", "4" => "", "5" => "", "6" => "" },
			 :level_field_attributes => { :"product_#{hardware_ci.id}" => "0", :"asset_state_#{hardware_ci.id}" => "#{rand(1..5)}" } }
			expect(response).to render_template(:partial => "cmdb/items_import/_status_page")
			expect(Sidekiq::Queues.jobs_by_queue['app_import'].count).to eql(prev_job_count + 1)
			expect(@account.reload.config_items_import).not_to be_nil
			get :status_message, :format => 'json'
			expect(response).to be_successful
			expect(response.body).to match(/true/)
		end
		
		context "import worker cases", :sidekiq_testing_inline do
			before do
				@account.reload
      end

			it "should create a asset" do
				item_name = "Hardware-CI-1"
				destroy_all_ci_by_name(item_name)
				csv_values = [[item_name,"low","","","","","","",item_name,"","Dell Latitude i7","","","","","","","In Use","",item_name,"","","","","","","","","",item_name]]
				create_csv_file(csv_file_location, csv_headers, csv_values)
				post :create, :format => 'html', params: { :cmdb_config_item => { :ci_type_id => "#{hardware_ci.id}"}, :commit => "Import", :type => "items", :file => file_obj }
				post :create, :format => 'html', params: { :cmdb_config_item => { :ci_type_id => "#{hardware_ci.id}", :match_by_field => "serial_number" }, :commit => "Import", :date_format => "1", :fields => {"0"=>"0", "1"=>"1", "2"=>"2", "3"=>"3", "4"=>"4", "5"=>"5", "6"=>"6", "7"=>"7", "8"=>"8", "9"=>"9"},
			 		:level_field_attributes => { :"product_#{hardware_ci.id}" => "0", :"asset_state_#{hardware_ci.id}" => "#{rand(1..5)}","vendor_#{hardware_ci.id}"=>"11", "cost_#{hardware_ci.id}"=>"12", "warranty_#{hardware_ci.id}"=>"13", "acquisition_date_#{hardware_ci.id}"=>"14", "warranty_expiry_date_#{hardware_ci.id}"=>"15", "domain_#{hardware_ci.id}"=>"16", "serial_number_#{hardware_ci.id}"=>"19", "last_audit_date_#{hardware_ci.id}"=>"18" } }
			 	expect(response).to be_successful
			 	get :show_import, :format => 'html'
			 	expect(response).to be_successful
			 	expect(response).to render_template(:partial => "cmdb/items_import/_status_page")
			 	csv_table = read_csv_file(csv_file_location)
			 	ci = @account.reload.config_items.find_by(name: item_name)
			 	expect(ci.name).to match(csv_table[0]['Name'])
			end

      it 'should create a asset with lookup fields' do
        custom_field = create_ci_type_field({ci_type_id: "#{hardware_ci.id}", col_type: 'dropdown', label: 'Location Lookup', field_type: 'custom_lookup', table_name: 'cmdb_ci_level_0_fields', column_name: 'lf_bigint_ci_01', field_options: {"data_source": '3'}})
        item_name = 'Hardware-CI-1'
        destroy_all_ci_by_name(item_name)
        csv_values = [[item_name, 'low', '', '', '', '', '', '', item_name, '', 'Dell Latitude i7', '', '', '', '', '', '', 'In Use', '', item_name, '', '', '', '', '', '', '', '', '', item_name, 'Europe']]
        create_csv_file(csv_file_location, csv_headers_with_lookup, csv_values)
        post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}"}, commit: 'Import', type: 'items', file: file_obj }
        post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}", match_by_field: 'serial_number' }, commit: 'Import', date_format: '1', fields: {'0' => '0', '1' => '1', '2' => '2', '3' => '3', '4' => '4', '5' => '5', '6' => '6', '7' => '7', '8' => '8', '9' => '9'},
          level_field_attributes: { :"product_#{hardware_ci.id}" => '0', :"asset_state_#{hardware_ci.id}" => "#{rand(1..5)}", "vendor_#{hardware_ci.id}" => '11', "cost_#{hardware_ci.id}" => '12', "warranty_#{hardware_ci.id}" => '13', "acquisition_date_#{hardware_ci.id}" => '14', "warranty_expiry_date_#{hardware_ci.id}" => '15', "domain_#{hardware_ci.id}" => '16', "serial_number_#{hardware_ci.id}" => '19', "last_audit_date_#{hardware_ci.id}" => '18', "#{custom_field.name}" => '19' } }
        expect(response).to be_successful
        get :show_import, format: 'html'
        expect(response).to be_successful
        expect(response).to render_template(partial: 'cmdb/items_import/_status_page')
        csv_table = read_csv_file(csv_file_location)
        ci = @account.reload.config_items.find_by(name: item_name)
        expect(ci.name).to match(csv_table[0]['Name'])
      end

      it 'should create a asset with nested field' do
        item_name = 'Hardware-CI-1'
        destroy_all_ci_by_name(item_name)
        custom_field = create_nested_custom_field(ci_type_id: hardware_ci.id)
        nested_field_hash(custom_field)[:field_values]
        dependent_fields = custom_field.nested_fields.pluck(:name)
        level1_picklist_value = custom_field.picklist_values.first
        level2_picklist_value = level1_picklist_value.sub_picklist_values.first
        level3_picklist_value = level2_picklist_value.sub_picklist_values.first
        csv_headers_with_nested = ['Name', 'Impact', 'Department', 'Used By', 'Managed By', 'Assigned On', 'Location', 'Description', 'Asset tag', 'Usage type', 'Product', 'Vendor', 'Cost', 'Warranty', 'Acquisition Date', 'Warranty Expiry Date', 'Domain', 'Asset State', 'Last Audit Date', 'Serial Number', 'OS', 'OS Version', 'OS Service Pack', 'Memory(GB)', 'Disk Space(GB)', 'CPU Speed(GHz)', 'CPU Core Count', 'MAC Address', 'UUID', 'Hostname', "#{dependent_fields.last}"]
        create_config_item({ ci_type_id: hardware_ci.id, level_field_attributes: {custom_field.name => level1_picklist_value.value, dependent_fields[0] => level2_picklist_value.value, dependent_fields[1] => level3_picklist_value.value}})
        csv_values = [[item_name, 'low', '', '', '', '', '', '', item_name, '', 'Dell Latitude i7', '', '', '', '', '', '', 'In Use', '', item_name, '', '', '', '', '', '', '', '', '', item_name, level1_picklist_value.value]]
        create_csv_file(csv_file_location, csv_headers_with_nested, csv_values)
        post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}"}, commit: 'Import', type: 'items', file: file_obj }
        post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}", match_by_field: 'serial_number' }, commit: 'Import', date_format: '1', fields: {'0' => '0', '1' => '1', '2' => '2', '3' => '3', '4' => '4', '5' => '5', '6' => '6', '7' => '7', '8' => '8', '9' => '9'},
          level_field_attributes: { :"product_#{hardware_ci.id}" => '0', :"asset_state_#{hardware_ci.id}" => "#{rand(1..5)}", "vendor_#{hardware_ci.id}" => '11', "cost_#{hardware_ci.id}" => '12', "warranty_#{hardware_ci.id}" => '13', "acquisition_date_#{hardware_ci.id}" => '14', "warranty_expiry_date_#{hardware_ci.id}" => '15', "domain_#{hardware_ci.id}" => '16', "serial_number_#{hardware_ci.id}" => '19', "last_audit_date_#{hardware_ci.id}" => '18', "#{dependent_fields.first}_#{hardware_ci.id}" => '30' } }
        expect(response).to be_successful
        get :show_import, format: 'html'
        expect(response).to be_successful
        expect(response).to render_template(partial: 'cmdb/items_import/_status_page')
        csv_table = read_csv_file(csv_file_location)
        ci = @account.reload.config_items.find_by(name: item_name)
        expect(ci.name).to match(csv_table[0]['Name'])
      end

      it 'should create a asset with correct bo lookup fields' do
        business_object, local_entity = create_test_bo
        allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
        allow(Lego::LegoRecord).to receive(:where).and_return(record_stub)
        bo_value = 'identity'
        bo_id = business_object.id
        bo_ds = "bo_#{bo_id}"
        custom_bo_field = create_ci_type_field({ci_type_id: "#{hardware_ci.id}", col_type: 'dropdown', field_type: 'custom_lookup', table_name: 'cmdb_ci_level_2_fields', column_name: 'lf_bigint_ci_01', field_options: {"data_source": bo_ds, "bo_id": bo_id, "conditions": []}})
        item_name = 'Hardware-CI-1'
        destroy_all_ci_by_name(item_name)
        csv_headers_with_bo_lookup = ['Name', 'Impact', 'Department', 'Used By', 'Managed By', 'Assigned On', 'Location', 'Description', 'Asset tag', 'Usage type', 'Product', 'Vendor', 'Cost', 'Warranty', 'Acquisition Date', 'Warranty Expiry Date', 'Domain', 'Asset State', 'Last Audit Date', 'Serial Number', 'OS', 'OS Version', 'OS Service Pack', 'Memory(GB)', 'Disk Space(GB)', 'CPU Speed(GHz)', 'CPU Core Count', 'MAC Address', 'UUID', 'Hostname', custom_bo_field.label]
        csv_values = [[item_name, 'low', '', '', '', '', '', '', item_name, '', 'Dell Latitude i7', '', '', '', '', '', '', 'In Use', '', bo_value, '', '', '', '', '', '', '', '', '', item_name, bo_value]]
        create_csv_file(csv_file_location, csv_headers_with_bo_lookup, csv_values)
        post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}"}, commit: 'Import', type: 'items', file: file_obj }
        post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}", match_by_field: 'serial_number' }, commit: 'Import', date_format: '1', fields: {'0' => '0', '1' => '1', '2' => '2', '3' => '3', '4' => '4', '5' => '5', '6' => '6', '7' => '7', '8' => '8', '9' => '9'},
          level_field_attributes: { :"product_#{hardware_ci.id}" => '0', :"asset_state_#{hardware_ci.id}" => "#{rand(1..5)}", "vendor_#{hardware_ci.id}" => '11', "cost_#{hardware_ci.id}" => '12', "warranty_#{hardware_ci.id}" => '13', "acquisition_date_#{hardware_ci.id}" => '14', "warranty_expiry_date_#{hardware_ci.id}" => '15', "domain_#{hardware_ci.id}" => '16', "serial_number_#{hardware_ci.id}" => '19', "last_audit_date_#{hardware_ci.id}" => '18', "#{custom_bo_field.name}" => '19' } }
        expect(response).to be_successful
        get :show_import, format: 'html'
        expect(response).to be_successful
        expect(response).to render_template(partial: 'cmdb/items_import/_status_page')
        csv_table = read_csv_file(csv_file_location)
        ci = @account.reload.config_items.find_by(name: item_name)
        expect(ci.name).to match(csv_table[0]['Name'])
      end

      it 'should create a asset with wrong bo lookup fields' do
        business_object, local_entity = create_test_bo
        allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
        allow(Lego::LegoRecord).to receive(:where).and_return(record_stub)
        bo_value = 'test'
        bo_id = business_object.id
        bo_ds = "bo_#{bo_id}"
        custom_bo_field = create_ci_type_field({ci_type_id: "#{hardware_ci.id}", col_type: 'dropdown', field_type: 'custom_lookup', table_name: 'cmdb_ci_level_2_fields', column_name: 'lf_bigint_ci_01', field_options: {"data_source": bo_ds, "bo_id": bo_id, "conditions": []}})
        item_name = 'Hardware-CI-1'
        destroy_all_ci_by_name(item_name)
        csv_headers_with_bo_lookup = ['Name', 'Impact', 'Department', 'Used By', 'Managed By', 'Assigned On', 'Location', 'Description', 'Asset tag', 'Usage type', 'Product', 'Vendor', 'Cost', 'Warranty', 'Acquisition Date', 'Warranty Expiry Date', 'Domain', 'Asset State', 'Last Audit Date', 'Serial Number', 'OS', 'OS Version', 'OS Service Pack', 'Memory(GB)', 'Disk Space(GB)', 'CPU Speed(GHz)', 'CPU Core Count', 'MAC Address', 'UUID', 'Hostname', custom_bo_field.label]
        csv_values = [[item_name, 'low', '', '', '', '', '', '', item_name, '', 'Dell Latitude i7', '', '', '', '', '', '', 'In Use', '', bo_value, '', '', '', '', '', '', '', '', '', item_name, bo_value]]
        create_csv_file(csv_file_location, csv_headers_with_bo_lookup, csv_values)
        post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}"}, commit: 'Import', type: 'items', file: file_obj }
        post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}", match_by_field: 'serial_number' }, commit: 'Import', date_format: '1', fields: {'0' => '0', '1' => '1', '2' => '2', '3' => '3', '4' => '4', '5' => '5', '6' => '6', '7' => '7', '8' => '8', '9' => '9'},
          level_field_attributes: { :"product_#{hardware_ci.id}" => '0', :"asset_state_#{hardware_ci.id}" => "#{rand(1..5)}", "vendor_#{hardware_ci.id}" => '11', "cost_#{hardware_ci.id}" => '12', "warranty_#{hardware_ci.id}" => '13', "acquisition_date_#{hardware_ci.id}" => '14', "warranty_expiry_date_#{hardware_ci.id}" => '15', "domain_#{hardware_ci.id}" => '16', "serial_number_#{hardware_ci.id}" => '19', "last_audit_date_#{hardware_ci.id}" => '18', "#{custom_bo_field.name}" => '19' } }
        expect(response).to be_successful
        get :show_import, format: 'html'
        expect(response).to be_successful
        expect(response).to render_template(partial: 'cmdb/items_import/_status_page')
        csv_table = read_csv_file(csv_file_location)
        ci = @account.reload.config_items.find_by(name: item_name)
        expect(ci.name).to match(csv_table[0]['Name'])
      end

      it 'should create a asset with a special character dropdown choice' do
        item_name = 'Hardware-CI-1'
        destroy_all_ci_by_name(item_name)
        custom_dropdown_choices = ['Vasanth &amp; Co', 'second_choice', 'third_choice']
        custom_dropdown_field = create_ci_type_field({ci_type_id: hardware_ci.id, col_type: 'dropdown', field_type: 'custom_dropdown', count: 3, choices: custom_dropdown_choices})
        csv_values = [[item_name, 'low', '', '', '', '', '', '', item_name, '', 'Dell Latitude i7', '', '', '', '', '', '', 'In Use', '', item_name, '', '', '', '', '', '', '', '', '', item_name, 'Vasanth & Co']]
        create_csv_file(csv_file_location, csv_headers, csv_values)
        post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}"}, commit: 'Import', type: 'items', file: file_obj }
        post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}", match_by_field: 'serial_number' }, commit: 'Import', date_format: '1', fields: {'0': '0', '1': '1', '2': '2', '3': '3', '4': '4', '5': '5', '6': '6', '7': '7', '8': '8', '9': '9'},
          level_field_attributes: { :"product_#{hardware_ci.id}" => '0', :"asset_state_#{hardware_ci.id}" => '17', "vendor_#{hardware_ci.id}" => '11', "cost_#{hardware_ci.id}" => '12', "warranty_#{hardware_ci.id}" => '13', "acquisition_date_#{hardware_ci.id}" => '14', "warranty_expiry_date_#{hardware_ci.id}" => '15', "domain_#{hardware_ci.id}" => '16', "serial_number_#{hardware_ci.id}" => '19', "last_audit_date_#{hardware_ci.id}" => '18', custom_dropdown_field.name => '30' } }
        expect(response).to be_successful
        get :show_import, format: 'html'
        expect(response).to be_successful
        expect(response).to render_template(partial: 'cmdb/items_import/_status_page')
        csv_table = read_csv_file(csv_file_location)
        ci = @account.reload.config_items.find_by(name: item_name)
        expect(ci.levelfield_values[custom_dropdown_field.name]).to match(custom_dropdown_choices[0])
        expect(ci.name).to match(csv_table[0]['Name'])
      end

			it "should create an asset with a special character asset state" do
				item_name = "Hardware-CI-2"
				destroy_all_ci_by_name(item_name)
				asset_state_name = Cmdb::CiTypeFieldValues.find_or_create_by(name: "new-state", ci_type_field_id: @account.ci_type_fields.find_by(name:"asset_state_#{hardware_ci.id}").id).name
				csv_values = [[item_name, "low", "", "", "", "", "", "", item_name, "", "Dell Latitude i7", "", "", "", "", "", "", asset_state_name, "", item_name, "", "", "", "", "", "", "", "", "", item_name]]
				create_csv_file(csv_file_location, csv_headers, csv_values)
				post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}"}, commit: "Import", type: "items", file: file_obj }
				post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}", match_by_field: "serial_number" }, commit: "Import", date_format: "1", fields: {"0" => "0", "1" => "1", "2" => "2", "3" => "3", "4" => "4", "5" => "5", "6" => "6", "7" => "7", "8" => "8", "9" => "9"},
			 		level_field_attributes: { :"product_#{hardware_ci.id}" => "0", :"asset_state_#{hardware_ci.id}" => "17", "vendor_#{hardware_ci.id}" => "11", "cost_#{hardware_ci.id}" => "12", "warranty_#{hardware_ci.id}" => "13", "acquisition_date_#{hardware_ci.id}" => "14", "warranty_expiry_date_#{hardware_ci.id}" => "15", "domain_#{hardware_ci.id}" => "16", "serial_number_#{hardware_ci.id}" => "19", "last_audit_date_#{hardware_ci.id}" => "18" } }
			 	expect(response).to be_successful
			 	get :show_import, format: 'html'
			 	expect(response).to be_successful
			 	expect(response).to render_template(partial: "cmdb/items_import/_status_page")
			 	ci = @account.reload.config_items.find_by(name: item_name)
			 	expect(ci.state_name).to match(asset_state_name)
			end

			it "should create a new item import for aws network interface asset type" do
				item_name = "AWS-Network-Interface-01"
				destroy_all_ci_by_name(item_name)
				csv_values = [[item_name, "low", "", "", "", "", "", "", item_name, "", "Fast NW Routing Card", "", "", "", "", "", "", "In Use", "", item_name, "", "", "", "", "", "", "", "", "", item_name]]
				create_csv_file(csv_file_location, csv_headers, csv_values)
				aws_network_interface_ci = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:aws_network_interface])
				post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{aws_network_interface_ci.id}" }, commit: "Import", type: "items", file: file_obj }
				expect(response).to be_successful
				post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{aws_network_interface_ci.id}" }, commit: "Import", date_format: "1", fields: { "0" => "0", "1" => "", "2" => "", "3" => "", "4" => "", "5" => "", "6" => "" },
																								level_field_attributes: { "product_#{aws_network_interface_ci.id}": "0", "asset_state_#{aws_network_interface_ci.id}": "#{rand(1..5)}" } }
				expect(response).to be_successful
				get :show_import, format: 'html'
				expect(response).to be_successful
				expect(response).to render_template(partial: "cmdb/items_import/_status_page")
				csv_table = read_csv_file(csv_file_location)
				ci = @account.reload.config_items.find_by(name: item_name)
				expect(ci.name).to match(csv_table[0]['Name'])
			end

			it "should create a new item import for aws ec2 asset type" do
				item_name = "AWS-EC2-01"
				destroy_all_ci_by_name(item_name)
				csv_values = [[item_name, "low", "", "", "", "", "", "", item_name, "", "EC2-Service-01", "", "", "", "", "", "", "In Use", "", item_name, "", "", "", "", "", "", "", "", "", item_name]]
				create_csv_file(csv_file_location, csv_headers, csv_values)
				aws_pia_ci = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:aws_public_ip_address])
				@account.ci_types.create(account_id: @account.id, description: '', name: "ec2_#{@account_id}", label: 'EC2', is_default: 1, parent_ci_type: aws_pia_ci.id, ancestry: aws_pia_ci.id, ancestry_depth: 2, ref_id: Cmdb::CmdbConstants::CI_TYPES[:ec2])
				aws_ec2_ci = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:ec2])
				post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{aws_ec2_ci.id}" }, commit: "Import", type: "items", file: file_obj }
				expect(response).to be_successful
				instance_id_field = Cmdb::CiTypeField.find_by(name: "instance_id_#{aws_pia_ci.id}")
				allow(Cmdb::CiType).to(receive(:ec2_unique_field).and_return(instance_id_field))
				post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{aws_ec2_ci.id}" }, commit: "Import", date_format: "1", fields: { "0" => "0", "1" => "", "2" => "", "3" => "", "4" => "", "5" => "", "6" => "" },
																								level_field_attributes: { "product_#{aws_ec2_ci.id}": "0", "asset_state_#{aws_ec2_ci.id}": "#{rand(1..5)}" } }
				expect(response).to be_successful
				get :show_import, format: 'html'
				expect(response).to be_successful
				expect(response).to render_template(partial: "cmdb/items_import/_status_page")
				csv_table = read_csv_file(csv_file_location)
				ci = @account.reload.config_items.find_by(name: item_name)
				expect(ci.name).to match(csv_table[0]['Name'])
				aws_ec2_ci.delete
			end

			it "should update hardware assets with same serial number" do
				item_name = "Hardware-CI-With-Same-Serial-Number"
				item_name_from_csv = "#{item_name}_from_csv"
				item_serail_no = "#{item_name}_serial_number"
				item_asset_tag = "#{item_name}_asset_tag"
				destroy_all_ci_by_name(item_name)
				csv_values = [[item_name_from_csv,"low","","","","","","","#{item_asset_tag}_1","","Dell Latitude i7","","","","","","","In Use","",item_serail_no,"","","","","","","","","",item_name]]
				create_csv_file(csv_file_location, csv_headers, csv_values)
				ci = @account.config_items.create(:name=>item_name, :ci_type_id => hardware_ci.id, :asset_tag => item_asset_tag, :level_field_attributes => { "serial_number_#{hardware_ci.id}" => item_serail_no })
				post :create, :format => 'html', params: { :cmdb_config_item => { :ci_type_id => "#{hardware_ci.id}"}, :commit => "Import", :type => "items", :file => file_obj }
				post :create, :format => 'html', params: { :cmdb_config_item => { :ci_type_id => "#{hardware_ci.id}", :match_by_field => "serial_number" }, :commit => "Import", :date_format => "1", :fields => {"0"=>"0", "1"=>"1", "2"=>"2", "3"=>"3", "4"=>"4", "5"=>"5", "6"=>"6", "7"=>"7", "8"=>"8", "9"=>"9"},
			 		:level_field_attributes => { :"product_#{hardware_ci.id}" => "0", :"asset_state_#{hardware_ci.id}" => "#{rand(1..5)}","vendor_#{hardware_ci.id}"=>"11", "cost_#{hardware_ci.id}"=>"12", "warranty_#{hardware_ci.id}"=>"13", "acquisition_date_#{hardware_ci.id}"=>"14", "warranty_expiry_date_#{hardware_ci.id}"=>"15", "domain_#{hardware_ci.id}"=>"16", "serial_number_#{hardware_ci.id}"=>"19", "last_audit_date_#{hardware_ci.id}"=>"18" } }
				csv_table = read_csv_file(csv_file_location)
				expect(ci.reload.name).to eq(csv_table[0]['Name'])
			end

			it "should update hardware assets with same name" do
				item_name = "Hardware-CI-With-Same-Name"
				item_asset_tag = "#{item_name}_asset_tag"
				destroy_all_ci_by_name(item_name)
				csv_values = [[item_name,"low","","","","","","","#{item_asset_tag}_1","","Dell Latitude i7","","","","","","","In Use","","","","","","","","","","","",item_name]]
				create_csv_file(csv_file_location, csv_headers, csv_values)
				ci = @account.config_items.create(:name=>item_name, :ci_type_id => hardware_ci.id, :asset_tag => item_asset_tag, :level_field_attributes => {})
				post :create, :format => 'html', params: { :cmdb_config_item => { :ci_type_id => "#{hardware_ci.id}"}, :commit => "Import", :type => "items", :file => file_obj }
				post :create, :format => 'html', params: { :cmdb_config_item => { :ci_type_id => "#{hardware_ci.id}", :match_by_field => "name" }, :commit => "Import", :date_format => "1", :fields => {"0"=>"0", "1"=>"1", "2"=>"2", "3"=>"3", "4"=>"4", "5"=>"5", "6"=>"6", "7"=>"7", "8"=>"8", "9"=>"9"},
			 		:level_field_attributes => { :"product_#{hardware_ci.id}" => "0", :"asset_state_#{hardware_ci.id}" => "#{rand(1..5)}","vendor_#{hardware_ci.id}"=>"11", "cost_#{hardware_ci.id}"=>"12", "warranty_#{hardware_ci.id}"=>"13", "acquisition_date_#{hardware_ci.id}"=>"14", "warranty_expiry_date_#{hardware_ci.id}"=>"15", "domain_#{hardware_ci.id}"=>"16", "serial_number_#{hardware_ci.id}"=>"19", "last_audit_date_#{hardware_ci.id}"=>"18" } }
				csv_table = read_csv_file(csv_file_location)
				cis = @account.reload.config_items.reload.where(name: item_name)
				expect(cis.count).to eq(1)
				expect(ci.reload.asset_tag).to eq(csv_table[0]["Asset tag"])
			end

			it "should update aws network interface assets with same name" do
				item_name = "AWS-NI-With-Same-Name"
				item_asset_tag = "#{item_name}_asset_tag"
				destroy_all_ci_by_name(item_name)
				csv_values = [[item_name, "low", "", "", "", "", "", "", "#{item_asset_tag}_1", "", "Fast NW Routing Card", "", "", "", "", "", "", "In Use", "", "", "", "", "", "", "", "", "", "", "", item_name]]
				create_csv_file(csv_file_location, csv_headers, csv_values)
				aws_network_interface_ci = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:aws_network_interface])
				ci = @account.config_items.create(name: item_name, ci_type_id: aws_network_interface_ci.id, asset_tag: item_asset_tag, level_field_attributes: {})
				post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{aws_network_interface_ci.id}"}, commit: "Import", type: "items", file: file_obj }
				post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{aws_network_interface_ci.id}", match_by_field: "name" }, commit: "Import", date_format: "1", fields: {"0" => "0", "1" => "1", "2" => "2", "3" => "3", "4" => "4", "5" => "5", "6" => "6", "7" => "7", "8" => "8", "9" => "9"},
																								level_field_attributes: { :"product_#{aws_network_interface_ci.id}" => "0", :"asset_state_#{aws_network_interface_ci.id}" => "#{rand(1..5)}", "vendor_#{aws_network_interface_ci.id}" => "11", "cost_#{aws_network_interface_ci.id}" => "12", "warranty_#{aws_network_interface_ci.id}" => "13", "acquisition_date_#{aws_network_interface_ci.id}" => "14", "warranty_expiry_date_#{aws_network_interface_ci.id}" => "15", "domain_#{aws_network_interface_ci.id}" => "16", "serial_number_#{aws_network_interface_ci.id}" => "19", "last_audit_date_#{aws_network_interface_ci.id}" => "18" } }
				csv_table = read_csv_file(csv_file_location)
				cis = @account.reload.config_items.reload.where(name: item_name)
				expect(cis.count).to eq(1)
				expect(ci.reload.asset_tag).to eq(csv_table[0]["Asset tag"])
			end

			it "should fail import by name when already two assets with same name exists." do
				item_name = "Hardware-CI-With-Same-Name-And-Diff-Serial_Number"
				item_serail_no = "#{item_name}_serial_number"
				item_asset_tag = "#{item_name}_asset_tag"
				destroy_all_ci_by_name(item_name)
				csv_values = [[item_name,"low","","","","","","","#{item_asset_tag}_1","","Dell Latitude i7","","","","","","","In Use","","#{item_serail_no}_1","","","","","","","","","",item_name]]
				create_csv_file(csv_file_location, csv_headers, csv_values)
				ci1 = @account.config_items.create(:name=>item_name, :asset_tag => item_asset_tag, :ci_type_id => hardware_ci.id, :level_field_attributes => { "serial_number_#{hardware_ci.id}" => "#{item_serail_no}_1" })
				ci2 = @account.config_items.create(:name=>item_name, :asset_tag => item_asset_tag, :ci_type_id => hardware_ci.id, :level_field_attributes => { "serial_number_#{hardware_ci.id}" => "#{item_serail_no}_2" })
				post :create, :format => 'html', params: { :cmdb_config_item => { :ci_type_id => "#{hardware_ci.id}"}, :commit => "Import", :type => "items", :file => file_obj }
				post :create, :format => 'html', params: { :cmdb_config_item => { :ci_type_id => "#{hardware_ci.id}", :match_by_field => "name" }, :commit => "Import", :date_format => "1", :fields => {"0"=>"0", "1"=>"1", "2"=>"2", "3"=>"3", "4"=>"4", "5"=>"5", "6"=>"6", "7"=>"7", "8"=>"8", "9"=>"9"},
			 		:level_field_attributes => { :"product_#{hardware_ci.id}" => "0", :"asset_state_#{hardware_ci.id}" => "#{rand(1..5)}","vendor_#{hardware_ci.id}"=>"11", "cost_#{hardware_ci.id}"=>"12", "warranty_#{hardware_ci.id}"=>"13", "acquisition_date_#{hardware_ci.id}"=>"14", "warranty_expiry_date_#{hardware_ci.id}"=>"15", "domain_#{hardware_ci.id}"=>"16", "serial_number_#{hardware_ci.id}"=>"19", "last_audit_date_#{hardware_ci.id}"=>"18" } }
				csv_table = read_csv_file(csv_file_location)
				expect(ci1.asset_tag).not_to eq(csv_table[0]["Asset tag"])
				expect(ci2.asset_tag).not_to eq(csv_table[0]["Asset tag"])
			end

			it 'should parse date fields in the format given by user' do
				item_name = 'Hardware-CI-Test-Date-Field'
				destroy_all_ci_by_name(item_name)
				selected_date_format = Cmdb::ConfigItem::DATE_FORMAT_FOR_UI["DD-MM-YYYY HH:mm"]
				valid_date1 = '28/10/2021 5:00'
				valid_date2 = '30-10-2021'
				csv_values = [[item_name, 'low', '', '', '', valid_date1, '', 'Dell Latitude i7', item_name, '', 'Dell', '', '', '', valid_date1, valid_date2, '', 'In Use', valid_date1, item_name, '', '', '', '', '', '', '', '', '', '']]
				create_csv_file(csv_file_location, csv_headers, csv_values)
				post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}" }, commit: 'Import', type: 'items', file: file_obj }
				post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}", match_by_field: 'serial_number' }, commit: 'Import', date_format: selected_date_format, fields: { '0': '0', '1': '1', '2': '2', '3': '3', '4': '4', '5': '5', '6': '6', '7': '7', '8': '8', '9': '9' },
			 		 level_field_attributes: { "product_#{hardware_ci.id}": '0', "asset_state_#{hardware_ci.id}": "#{rand(1..5)}", "vendor_#{hardware_ci.id}": '11', "cost_#{hardware_ci.id}": '12', "warranty_#{hardware_ci.id}": '13', "acquisition_date_#{hardware_ci.id}": '14', "warranty_expiry_date_#{hardware_ci.id}": '15', "domain_#{hardware_ci.id}": '16', "serial_number_#{hardware_ci.id}": '19', "last_audit_date_#{hardware_ci.id}": '18' } }
			 	ci = @account.reload.config_items.find_by(name: item_name)
			 	expect(ci.assigned_on).to eq(Time.zone.parse(DateTime.strptime( valid_date1, Cmdb::ConfigItem::DATE_FORMAT_FOR_RESQUE[selected_date_format].split('-').join('/')).to_fs(:db)))
			end

			it 'should parse end_of_life date fields in the format given by user' do
				allow(Workspace).to receive(:single_workspace_mode).and_return(true)
				item_name = 'Hardware-CI-Test-Date-Field'
				destroy_all_ci_by_name(item_name)
				selected_date_format = Cmdb::ConfigItem::DATE_FORMAT_FOR_UI["DD-MM-YYYY HH:mm"] # this format is for import selecting  for eol , we will be considering DD-MM-YYYY format
				valid_date1 = '28/10/2021 5:00'
				valid_date2 = '30-10-2021'
				csv_values = [[item_name, 'low', '', '', '', valid_date1, '', 'Dell Latitude i7', item_name, valid_date2, valid_date1, valid_date2, '', '', '', valid_date1, valid_date2, '', 'In Use', valid_date1, item_name, '', '', '', '', '', '', '', '', '', '']]
				create_csv_file(csv_file_location, csv_headers_with_eol, csv_values)
				post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}" }, commit: 'Import', type: 'items', file: file_obj }
				post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}", match_by_field: 'serial_number' }, commit: 'Import', date_format: selected_date_format, fields: { '0': '0', '1': '1', '2': '2', '3': '3', '4': '4', '5': '5', '7': '7', '8': '8', '9': '9', '11': '11', '12': '13' , '13': '11'},
						level_field_attributes: { "product_#{hardware_ci.id}": '0', "asset_state_#{hardware_ci.id}": "#{rand(1..5)}", "vendor_#{hardware_ci.id}": '15', "cost_#{hardware_ci.id}": '13', "warranty_#{hardware_ci.id}": '14', "acquisition_date_#{hardware_ci.id}": '15', "warranty_expiry_date_#{hardware_ci.id}": '16', "domain_#{hardware_ci.id}": '17', "serial_number_#{hardware_ci.id}": '18', "last_audit_date_#{hardware_ci.id}": '19' } }
				ci = @account.reload.config_items.find_by(name: item_name)
				expect(ci.end_of_life.to_s).to eq("2021-10-30")
			end

			it 'should fail import when there is date format mismatch for date fields' do
				hardware1 = 'Hardware-CI-1'
				hardware2 = 'Hardware-CI-2'
				destroy_all_ci_by_name(hardware1)
				destroy_all_ci_by_name(hardware2)
				selected_date_format = Cmdb::ConfigItem::DATE_FORMAT_FOR_UI["DD-MM-YYYY HH:mm"]
				valid_date1 = '28/10/2021 5:00'
				valid_date2 = '30-10-2021'
				invalid_date = '12/24/2021 3:16' # MM-DD-YYYY HH:mmm
				csv_values = [[hardware1, 'low', '', '', '', invalid_date, '', 'Dell Latitude i7', hardware1, '', 'Dell', '', '', '', valid_date1, valid_date2, '', 'In Use', valid_date1, hardware1, '', '', '', '', '', '', '', '', '', ''],
				 [hardware2, 'low', '', '', '', valid_date1, '', 'Dell Latitude i7', hardware1, '', 'Dell', '', '', '', valid_date1, valid_date2, '', 'In Use', invalid_date, hardware2, '', '', '', '', '', '', '', '', '', '', '']]
				create_csv_file(csv_file_location, csv_headers, csv_values)
				post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}" }, commit: 'Import', type: 'items', file: file_obj }
				post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}", match_by_field: 'serial_number' }, commit: 'Import', date_format: selected_date_format, fields: { '0': '0', '1': '1', '2': '2', '3': '3', '4': '4', '5': '5', '6': '6', '7': '7', '8': '8', '9': '9' },
			 		 level_field_attributes: { "product_#{hardware_ci.id}": '0', "asset_state_#{hardware_ci.id}": "#{rand(1..5)}", "vendor_#{hardware_ci.id}": '11', "cost_#{hardware_ci.id}": '12', "warranty_#{hardware_ci.id}": '13', "acquisition_date_#{hardware_ci.id}": '14', "warranty_expiry_date_#{hardware_ci.id}": '15', "domain_#{hardware_ci.id}": '16', "serial_number_#{hardware_ci.id}": '19', "last_audit_date_#{hardware_ci.id}": '18' } }
			 	expect(@account.reload.config_items.find_by(name: hardware1)).to eq(nil)
			 	expect(@account.reload.config_items.find_by(name: hardware2)).to eq(nil)
			end

			it 'should fail import when user is deactivated or email is a configs reply email' do
				hardware1 = 'Hardware-CI-1'
				hardware2 = 'Hardware-CI-2'
				hardware3 = 'Hardware-CI-3'
				destroy_all_ci_by_name(hardware1)
				destroy_all_ci_by_name(hardware2)
				destroy_all_ci_by_name(hardware3)
				config_email = @account.email_configs.first.reply_email
				user = add_new_user(@account, { deleted: true })
				deactivated_email = user.email
				csv_values = [[hardware1, 'low', '', config_email, '', '', '', 'Dell Latitude i7', hardware1, '', 'Dell', '', '', '', '', '', '', 'In Use', '', hardware1, '', '', '', '', '', '', '', '', '', ''],
				 [hardware2, 'low', '', '', config_email, '', '', 'Dell Latitude i7', hardware2, '', 'Dell', '', '', '', '', '', '', 'In Use', '', hardware2, '', '', '', '', '', '', '', '', '', '', ''],
				 [hardware3, 'low', '', deactivated_email, '', '', '', 'Dell Latitude i7', hardware3, '', 'Dell', '', '', '', '', '', '', 'In Use', '', hardware2, '', '', '', '', '', '', '', '', '', '', '']]
				create_csv_file(csv_file_location, csv_headers, csv_values)
				post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}" }, commit: 'Import', type: 'items', file: file_obj }
				post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}", match_by_field: 'serial_number' }, commit: 'Import', date_format: 1, fields: { '0': '0', '1': '1', '2': '2', '3': '3', '4': '4', '5': '5', '6': '6', '7': '7', '8': '8', '9': '9' },
			 		 level_field_attributes: { "product_#{hardware_ci.id}": '0', "asset_state_#{hardware_ci.id}": "#{rand(1..5)}", "vendor_#{hardware_ci.id}": '11', "cost_#{hardware_ci.id}": '12', "warranty_#{hardware_ci.id}": '13', "acquisition_date_#{hardware_ci.id}": '14', "warranty_expiry_date_#{hardware_ci.id}": '15', "domain_#{hardware_ci.id}": '16', "serial_number_#{hardware_ci.id}": '19', "last_audit_date_#{hardware_ci.id}": '18' } }
			 	expect(@account.reload.config_items.find_by(name: hardware1)).to eq(nil)
			 	expect(@account.config_items.find_by(name: hardware2)).to eq(nil)
			 	expect(@account.config_items.find_by(name: hardware3)).to eq(nil)
			end
		end
	end

	describe "#status_message" do
		before do
			@account.reload
    end

		it "should render json about the status of import" do
			allow_any_instance_of(Cmdb::ItemsImportController).to receive(:get_others_hash_key).and_return(nil)
			get :status_message, :format => 'json'
			json_response = JSON.parse(response.body)
			expect(json_response).not_to be_nil
			expect(json_response['success']).to be true
			expect(json_response["status"]).not_to be_nil
			expect(json_response["import_status"].try(:[], "total")).not_to be_nil
    end
	end

	context "with access control", :sidekiq_testing_inline do
		before do
			@account.reload
			File.delete(csv_file_location) if File.exist?(csv_file_location)
      stub_access_control
    end

		include_context "setup asset roles and items"

		describe "create" do
			before do
				@account.reload
				File.delete(csv_file_location) if File.exist?(csv_file_location)
      end

			it "should create an asset managed by a agent with manage_ci restricted privileges" do
				log_in(edit_restricted_agent)
				item_name = "restricted-asset-success"
				destroy_all_ci_by_name(item_name)
				csv_values = [[item_name, 'low', '', '', edit_restricted_agent.email, '', '', '', item_name, '', '', '', '', '', '', '', '', 'In Use', '', item_name, '', '', '', '', '', '', '', '', '', item_name]]
				create_csv_file(csv_file_location, csv_headers, csv_values)
				post :create, :format => 'html', params: { :cmdb_config_item => { :ci_type_id => "#{hardware_ci.id}"}, :commit => "Import", :type => "items", :file => file_obj }
				post :create, :format => 'html', params: { :cmdb_config_item => { :ci_type_id => "#{hardware_ci.id}", :match_by_field => "serial_number" }, :commit => "Import", :date_format => "1", :fields => {"0"=>"0", "1"=>"1", "2"=>"2", "3"=>"3", "4"=>"4", "5"=>"5", "6"=>"6", "7"=>"7", "8"=>"8", "9"=>"9", "10"=>"10"},
					 :level_field_attributes => { :"product_#{hardware_ci.id}" => "0", :"asset_state_#{hardware_ci.id}" => "#{rand(1..5)}","vendor_#{hardware_ci.id}"=>"11", "cost_#{hardware_ci.id}"=>"12", "warranty_#{hardware_ci.id}"=>"13", "acquisition_date_#{hardware_ci.id}"=>"14", "warranty_expiry_date_#{hardware_ci.id}"=>"15", "domain_#{hardware_ci.id}"=>"16", "serial_number_#{hardware_ci.id}"=>"19", "last_audit_date_#{hardware_ci.id}"=>"18" } }
			 	expect(response).to be_successful
			 	get :show_import, :format => 'html'
			 	expect(response).to be_successful
			 	expect(response).to render_template(:partial => "cmdb/items_import/_status_page")
				csv_table = read_csv_file(csv_file_location)
			 	ci = @account.config_items.find_by(name: item_name)
			 	expect(ci.name).to match(csv_table[0]['Name'])
			end
		end
		
		describe "update" do
			before do
				@account.reload
				File.delete(csv_file_location) if File.exist?(csv_file_location)
      end

			it "should not update an asset in a group with manage_ci privilege" do
				log_in(edit_spec_group_agent)
				description = "updated-description-#{rand(500)}"
				ci_type = unprivileged_group_asset.ci_type
				csv_values = [[unprivileged_group_asset.name, 'high', '', '', '', '', '', description, unprivileged_group_asset.name, '', unprivileged_group_asset.name, '', '', '', '', '', '', 'In Use', '', unprivileged_group_asset.name, '', '', '', '', '', '', '', '', '', unprivileged_group_asset.name]]
				create_csv_file(csv_file_location, csv_headers, csv_values)
				post :create, :format => 'html', params: { :cmdb_config_item => { :ci_type_id => "#{ci_type.id}"}, :commit => "Import", :type => "items", :file => file_obj }
				post :create, :format => 'html', params: { :cmdb_config_item => { :ci_type_id => "#{ci_type.id}", :match_by_field => "name" }, :commit => "Import", :date_format => "1", :fields => {"0"=>"0", "1"=>"1", "2"=>"2", "3"=>"3", "4"=>"4", "5"=>"5", "6"=>"6", "7"=>"7", "8"=>"8", "9"=>"9", "10"=>"10"},
					 :level_field_attributes => { :"product_#{ci_type.id}" => "0", :"asset_state_#{ci_type.id}" => "#{rand(1..5)}","vendor_#{ci_type.id}"=>"11", "cost_#{ci_type.id}"=>"12", "warranty_#{ci_type.id}"=>"13", "acquisition_date_#{ci_type.id}"=>"14", "warranty_expiry_date_#{ci_type.id}"=>"15", "domain_#{ci_type.id}"=>"16", "serial_number_#{ci_type.id}"=>"19", "last_audit_date_#{ci_type.id}"=>"18" } }
			 	expect(response).to be_successful
			 	get :show_import, :format => 'html'
			 	expect(response).to be_successful
			 	expect(response).to render_template(:partial => "cmdb/items_import/_status_page")
				csv_table = read_csv_file(csv_file_location)
				ci = @account.config_items.find_by(name: unprivileged_group_asset.name)
				expect(ci.description).not_to eq(csv_table[0]['Description'])
			end
			it "should update an asset managed by a agent with manage_ci restricted privileges" do
				log_in(edit_restricted_agent)
				hardware.update(agent_id: edit_restricted_agent.id)
				item_name = hardware.name
				csv_values = [[item_name, 'high', '', '', '', '', '', Faker::Lorem.sentence(word_count: 1), item_name, '', '', '', '', '', '', '', '', 'In Use', '', item_name, '', '', '', '', '', '', '', '', '', item_name]]
				create_csv_file(csv_file_location, csv_headers, csv_values)
				post :create, :format => 'html', params: { :cmdb_config_item => { :ci_type_id => "#{hardware_ci.id}"}, :commit => "Import", :type => "items", :file => file_obj }
				post :create, :format => 'html', params: { :cmdb_config_item => { :ci_type_id => "#{hardware_ci.id}", :match_by_field => "name" }, :commit => "Import", :date_format => "1", :fields => {"0"=>"0", "1"=>"1", "2"=>"2", "3"=>"3", "4"=>"4", "5"=>"5", "6"=>"6", "7"=>"7", "8"=>"8", "9"=>"9", "10"=>"10"},
					 :level_field_attributes => { :"product_#{hardware_ci.id}" => "0", :"asset_state_#{hardware_ci.id}" => "#{rand(1..5)}","vendor_#{hardware_ci.id}"=>"11", "cost_#{hardware_ci.id}"=>"12", "warranty_#{hardware_ci.id}"=>"13", "acquisition_date_#{hardware_ci.id}"=>"14", "warranty_expiry_date_#{hardware_ci.id}"=>"15", "domain_#{hardware_ci.id}"=>"16", "serial_number_#{hardware_ci.id}"=>"19", "last_audit_date_#{hardware_ci.id}"=>"18" } }
			 	expect(response).to be_successful
			 	get :show_import, :format => 'html'
			 	expect(response).to be_successful
			 	expect(response).to render_template(:partial => "cmdb/items_import/_status_page")
				csv_table = read_csv_file(csv_file_location)
				ci = @account.config_items.find_by(name: hardware.name)
				expect(ci.name).to match(csv_table[0]['Name'])
				expect(ci.impact).to eq(Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[csv_table[0]["Impact"].to_sym])
				expect(ci.description).to eq(csv_table[0]["Description"])
			end
		end
	end

  context 'With Service Health enabled', :sidekiq_testing_inline do

    before_all do
      @account.ci_types.services.ci_type_fields.where("field_type != 'default_health' ").destroy_all
    end

    it 'should create services from csv with no custom fields configured' do
      item_name = "Services_#{Time.now.to_i}"
      csv_values = [[item_name, 'low', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '']]
      create_csv_file(csv_file_location, csv_headers, csv_values)
      post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{Cmdb::CiType.services.id}"}, match_by_field: 'name', commit: 'Import', type: 'items', file: file_obj }
      post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{Cmdb::CiType.services.id}", match_by_field: '' }, commit: 'Import', date_format: '', fields: {'0': '0', '1': '1', '2': '', '3': '', '4': '', '5': '', '6': '', '7': '', '8': '', '9': ''} }
      expect(response).to be_successful
      get :show_import, format: 'html'
      expect(response).to be_successful
      expect(response).to render_template(partial: "cmdb/items_import/_status_page")
      ci = @account.config_items.find_by(name: item_name)
      expect(ci.name).to match(item_name)
    end

    it 'should update services from csv with no custom fields configured' do
      item_name = "Services_#{Time.now.to_i}"
      create_config_item(name: item_name, ci_type_id: Cmdb::CiType.services.id, impact: Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low])
      csv_values = [[item_name, 'high', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '']]
      create_csv_file(csv_file_location, csv_headers, csv_values)
      post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{Cmdb::CiType.services.id}"}, commit: 'Import', type: 'items', file: file_obj }
      post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{Cmdb::CiType.services.id}", match_by_field: 'name' }, commit: "Import", date_format: '', fields: {'0': '0', '1': '1', '2': '', '3': '', '4': '', '5': '', '6': '', '7': '', '8': '', '9': ''} }
      expect(response).to be_successful
      get :show_import, format: 'html'
      expect(response).to be_successful
      expect(response).to render_template(partial: "cmdb/items_import/_status_page")
      ci = @account.config_items.find_by(name: item_name)
      expect(ci.impact).to match(Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:high])
    end

    it 'should update services from csv without changing health value' do
      item_name = "Services_#{Time.now.to_i}"
      ci = create_config_item(name: item_name, ci_type_id: Cmdb::CiType.services.id, impact: Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low])
      ci.from_health_updater = true
      ci.update!("level_field_attributes" => { "health_#{Cmdb::CiType.services.id}" => Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:needs_attention] })
      csv_values = [[item_name, 'high', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '']]
      create_csv_file(csv_file_location, csv_headers, csv_values)
      post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{Cmdb::CiType.services.id}"}, commit: 'Import', type: 'items', file: file_obj }
      post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{Cmdb::CiType.services.id}", match_by_field: 'name' }, commit: "Import", date_format: '', fields: {'0': '0', '1': '1', '2': '', '3': '', '4': '', '5': '', '6': '', '7': '', '8': '', '9': ''} }
      expect(response).to be_successful
      get :show_import, format: 'html'
      expect(response).to be_successful
      expect(response).to render_template(partial: "cmdb/items_import/_status_page")
      ci.reload
      expect(ci.impact).to match(Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:high])
      expect(ci.health).to match(Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:needs_attention])
    end
  end

	context 'ESM', :sidekiq_testing_inline do
		let(:hardware_asset) { create_config_item({  workspace_id: Workspace.primary_workspace.display_id, ci_type_id: @account.ci_types.hardware }) }
		let(:csv_headers_with_esm) { ['Name', 'Impact', 'Department', 'Used By', 'Managed By', 'Assigned On', 'Location', 'Description', 'Asset tag', 'Usage type', 'Managed By Group', 'Workspace', 'Product', 'Vendor', 'Cost', 'Warranty', 'Acquisition Date', 'Warranty Expiry Date', 'Domain', 'Asset State', 'Last Audit Date', 'Serial Number', 'OS', 'OS Version', 'OS Service Pack', 'Memory(GB)', 'Disk Space(GB)', 'CPU Speed(GHz)', 'CPU Core Count', 'MAC Address', 'UUID', 'Hostname'] }

		before_all do
			RSpec::Mocks.with_temporary_scope do
			allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
			@deleted_workspace = create_workspaces({ state: Workspace::WORKSPACE_STATE[:archived] })
			ci_role = create_role({ privilege_list: [:view_ci, :manage_ci, :delete_ci] })
			@accessible_workspace, @inaccessible_workspace = create_workspaces, create_workspaces
			@another_accessible_workspace = create_workspaces
      ws_info = {
        workspace_info: [
          {workspace_id: @accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{role_id: ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]},
					{workspace_id: @another_accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{role_id: ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      @import_user = add_test_esm_agent(@account, ws_info)
      end
		end

		before(:each) do
			allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
			log_in(@import_user)
		end

		it 'should create asset in given workspace' do
			item_name = Faker::Lorem.characters(number: 30)
			csv_values = [[item_name, 'low', '', '', '', '', '', item_name, item_name, '', '', '', @accessible_workspace.name, '', '', '', '', '', '', '', 'In Use', '', '', '', '', '', '', '', '', '', '', '', '', '']]
			create_csv_file(csv_file_location, csv_headers_with_esm, csv_values)
			post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}" }, commit: 'Import', type: 'items', file: file_obj }
			post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}", match_by_field: 'name' }, commit: 'Import', date_format: '1', fields: { '0': '0', '1': '1', '2': '2', '3': '3', '4': '4', '5': '5', '7': '7', '8': '8', '9': '9', '11': '11', '12': '12' , '13': '13'},
					level_field_attributes: { :"product_#{hardware_ci.id}" => "0", :"asset_state_#{hardware_ci.id}" => "17", "vendor_#{hardware_ci.id}" => "11", "cost_#{hardware_ci.id}" => "12", "warranty_#{hardware_ci.id}" => "13", "acquisition_date_#{hardware_ci.id}" => "14", "warranty_expiry_date_#{hardware_ci.id}" => "15", "domain_#{hardware_ci.id}" => "16", "serial_number_#{hardware_ci.id}" => "19", "last_audit_date_#{hardware_ci.id}" => "18" } }
			asset = @account.reload.config_items.find_by(name: item_name)
			expect(asset.workspace_id).to eq(@accessible_workspace.display_id)
		end

		it 'should not create asset unaccessible workspace' do
			item_name = Faker::Lorem.characters(number: 30)
			csv_values = [[item_name, 'low', '', '', '', '', '', item_name, item_name, '', '', @inaccessible_workspace.name, '', '', '', '', '', '', '', 'In Use', '', '', '', '', '', '', '', '', '', '', '', '', '']]
			create_csv_file(csv_file_location, csv_headers_with_esm, csv_values)
			post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}" }, commit: 'Import', type: 'items', file: file_obj }
			post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}", match_by_field: 'serial_number' }, commit: 'Import', date_format: '1', fields: { '0': '0', '1': '1', '2': '2', '3': '3', '4': '4', '5': '5', '7': '7', '8': '8', '9': '9', '11': '11', '12': '13' , '13': '13'},
			level_field_attributes: { :"product_#{hardware_ci.id}" => "0", :"asset_state_#{hardware_ci.id}" => "17", "vendor_#{hardware_ci.id}" => "11", "cost_#{hardware_ci.id}" => "12", "warranty_#{hardware_ci.id}" => "13", "acquisition_date_#{hardware_ci.id}" => "14", "warranty_expiry_date_#{hardware_ci.id}" => "15", "domain_#{hardware_ci.id}" => "16", "serial_number_#{hardware_ci.id}" => "19", "last_audit_date_#{hardware_ci.id}" => "18" }}
			asset = @account.reload.config_items.find_by(name: item_name)
			expect(asset).to be_nil
		end

		it 'should not create asset when invalid workspace is given' do
			item_name = Faker::Lorem.characters(number: 30)
			invalid_workspace = Faker::Lorem.characters(number: 30)
			csv_values = [[item_name, 'low', '', '', '', '', '', item_name, item_name, '', '', invalid_workspace, '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '']]
			create_csv_file(csv_file_location, csv_headers_with_esm, csv_values)
			post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}" }, commit: 'Import', type: 'items', file: file_obj }
			post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}", match_by_field: 'serial_number' }, commit: 'Import', date_format: '1', fields: { '0': '0', '1': '1', '2': '2', '3': '3', '4': '4', '5': '5', '7': '7', '8': '8', '9': '9', '11': '11', '12': '13' , '13': '13'},
			level_field_attributes: { :"product_#{hardware_ci.id}" => "0", :"asset_state_#{hardware_ci.id}" => "17", "vendor_#{hardware_ci.id}" => "11", "cost_#{hardware_ci.id}" => "12", "warranty_#{hardware_ci.id}" => "13", "acquisition_date_#{hardware_ci.id}" => "14", "warranty_expiry_date_#{hardware_ci.id}" => "15", "domain_#{hardware_ci.id}" => "16", "serial_number_#{hardware_ci.id}" => "19", "last_audit_date_#{hardware_ci.id}" => "18" }}
			asset = @account.reload.config_items.find_by(name: item_name)
			expect(asset).to be_nil
		end

		it 'should not create asset in a deleted workspace' do
			item_name = Faker::Lorem.characters(number: 30)
			csv_values = [[item_name, 'low', '', '', '', '', '', item_name, item_name, '', '', @deleted_workspace.name, '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '']]
			create_csv_file(csv_file_location, csv_headers_with_esm, csv_values)
			post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}" }, commit: 'Import', type: 'items', file: file_obj }
			post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}", match_by_field: 'serial_number' }, commit: 'Import', date_format: '1', fields: { '0': '0', '1': '1', '2': '2', '3': '3', '4': '4', '5': '5', '7': '7', '8': '8', '9': '9', '11': '11', '12': '13' , '13': '13'},
			level_field_attributes: { :"product_#{hardware_ci.id}" => "0", :"asset_state_#{hardware_ci.id}" => "17", "vendor_#{hardware_ci.id}" => "11", "cost_#{hardware_ci.id}" => "12", "warranty_#{hardware_ci.id}" => "13", "acquisition_date_#{hardware_ci.id}" => "14", "warranty_expiry_date_#{hardware_ci.id}" => "15", "domain_#{hardware_ci.id}" => "16", "serial_number_#{hardware_ci.id}" => "19", "last_audit_date_#{hardware_ci.id}" => "18" }}
			asset = @account.reload.config_items.find_by(name: item_name)
			expect(asset).to be_nil
		end

		it 'should not update asset to invalid workspace/agent combination' do
			initial_impact = Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low]
			test_asset = create_config_item({ workspace_id: @accessible_workspace.display_id, ci_type_id: @account.ci_types.hardware, impact: initial_impact })
			ci_role = create_role({ privilege_list: [:view_ci, :manage_ci, :delete_ci] })
			ws_info = {
				workspace_info: [
					{ workspace_id: @accessible_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
				]
			}
			test_user = add_test_esm_agent(@account, ws_info)
			csv_values = [[test_asset.name, 'high', '', '', test_user.email, '', '', test_asset.name, test_asset.name, '', '', @another_accessible_workspace.name, '', '', '', '', '', '', '', 'In Use', '', '', '', '', '', '', '', '', '', '', '', '', '']]
			create_csv_file(csv_file_location, csv_headers_with_esm, csv_values)
			post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}" }, commit: 'Import', type: 'items', file: file_obj }
			post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}", match_by_field: 'name' }, commit: 'Import', date_format: '1', fields: { '0': '0', '1': '1', '2': '2', '3': '3', '4': '4', '5': '5', '7': '7', '8': '8', '9': '9', '11': '11', '12': '13' , '13': '13'},
			level_field_attributes: { :"product_#{hardware_ci.id}" => "0", :"asset_state_#{hardware_ci.id}" => "17", "vendor_#{hardware_ci.id}" => "11", "cost_#{hardware_ci.id}" => "12", "warranty_#{hardware_ci.id}" => "13", "acquisition_date_#{hardware_ci.id}" => "14", "warranty_expiry_date_#{hardware_ci.id}" => "15", "domain_#{hardware_ci.id}" => "16", "serial_number_#{hardware_ci.id}" => "19", "last_audit_date_#{hardware_ci.id}" => "18" }}
			asset = Cmdb::ConfigItem.find(test_asset.id)
			expect(asset.workspace_id).to eq(@accessible_workspace.display_id)
			expect(asset.impact).to eq(initial_impact)
		end

		it 'should update asset to valid workspace/agent combination' do
			test_asset = create_config_item({ workspace_id: @accessible_workspace.display_id, ci_type_id: @account.ci_types.hardware })
			csv_values = [[test_asset.name, 'high', '', '', @import_user.email, '', '', test_asset.name, test_asset.name, '', '', '', @another_accessible_workspace.name, '', '', '', '', '', '', '', 'In Use', '', '', '', '', '', '', '', '', '', '', '', '', '']]
			create_csv_file(csv_file_location, csv_headers_with_esm, csv_values)
			post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}" }, commit: 'Import', type: 'items', file: file_obj }
			post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}", match_by_field: 'name' }, commit: 'Import', date_format: '1', fields: { '0': '0', '1': '1', '2': '2', '3': '3', '4': '4', '5': '5', '7': '7', '8': '8', '9': '9', '11': '11', '12': '12' , '13': '13'},
			level_field_attributes: { :"product_#{hardware_ci.id}" => "0", :"asset_state_#{hardware_ci.id}" => "17", "vendor_#{hardware_ci.id}" => "11", "cost_#{hardware_ci.id}" => "12", "warranty_#{hardware_ci.id}" => "13", "acquisition_date_#{hardware_ci.id}" => "14", "warranty_expiry_date_#{hardware_ci.id}" => "15", "domain_#{hardware_ci.id}" => "16", "serial_number_#{hardware_ci.id}" => "19", "last_audit_date_#{hardware_ci.id}" => "18" } }
			asset = Cmdb::ConfigItem.find(test_asset.id)
			expect(asset.workspace_id).to eq(@another_accessible_workspace.display_id)
			expect(asset.agent_id).to eq(@import_user.id)
			expect(asset.impact).to eq(Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:high])
		end

		it 'should move asset to accessible workspace' do
			test_asset = create_config_item({ workspace_id: @accessible_workspace.display_id, ci_type_id: @account.ci_types.hardware })
			csv_values = [[test_asset.name, 'high', '', '', '', '', '', test_asset.name, test_asset.name, '', '', '', @another_accessible_workspace.name, '', '', '', '', '', '', '', 'In Use', '', '', '', '', '', '', '', '', '', '', '', '', '']]
			create_csv_file(csv_file_location, csv_headers_with_esm, csv_values)
			post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}" }, commit: 'Import', type: 'items', file: file_obj }
			post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}", match_by_field: 'name' }, commit: 'Import', date_format: '1', fields: { '0': '0', '1': '1', '2': '2', '3': '3', '4': '4', '5': '5', '7': '7', '8': '8', '9': '9', '11': '11', '12': '12' , '13': '13'},
			level_field_attributes: { :"product_#{hardware_ci.id}" => "0", :"asset_state_#{hardware_ci.id}" => "17", "vendor_#{hardware_ci.id}" => "11", "cost_#{hardware_ci.id}" => "12", "warranty_#{hardware_ci.id}" => "13", "acquisition_date_#{hardware_ci.id}" => "14", "warranty_expiry_date_#{hardware_ci.id}" => "15", "domain_#{hardware_ci.id}" => "16", "serial_number_#{hardware_ci.id}" => "19", "last_audit_date_#{hardware_ci.id}" => "18" } }
			asset = Cmdb::ConfigItem.find(test_asset.id)
			expect(asset.workspace_id).to eq(@another_accessible_workspace.display_id)
			expect(asset.impact).to eq(Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:high])
		end

		it 'should not move asset to a inaccessible workspace' do
			test_asset = create_config_item({ workspace_id: @accessible_workspace.display_id, ci_type_id: @account.ci_types.hardware })
			csv_values = [[test_asset.name, 'high', '', '', '', '', '', 'updated description', test_asset.name, '', '', @inaccessible_workspace.name, '', '', '', '', '', '', '', 'In Use', '', '', '', '', '', '', '', '', '', '', '', '', '']]
			create_csv_file(csv_file_location, csv_headers_with_esm, csv_values)
			post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}" }, commit: 'Import', type: 'items', file: file_obj }
			post :create, format: 'html', params: { cmdb_config_item: { ci_type_id: "#{hardware_ci.id}", match_by_field: 'name' }, commit: 'Import', date_format: '1', fields: { '0': '0', '1': '1', '2': '2', '3': '3', '4': '4', '5': '5', '7': '7', '8': '8', '9': '9', '11': '11', '12': '13' , '13': '13'},
			level_field_attributes: { :"product_#{hardware_ci.id}" => "0", :"asset_state_#{hardware_ci.id}" => "17", "vendor_#{hardware_ci.id}" => "11", "cost_#{hardware_ci.id}" => "12", "warranty_#{hardware_ci.id}" => "13", "acquisition_date_#{hardware_ci.id}" => "14", "warranty_expiry_date_#{hardware_ci.id}" => "15", "domain_#{hardware_ci.id}" => "16", "serial_number_#{hardware_ci.id}" => "19", "last_audit_date_#{hardware_ci.id}" => "18" } }
			asset = Cmdb::ConfigItem.find(test_asset.id)
			expect(asset.workspace_id).to eq(@accessible_workspace.display_id)
			expect(asset.description).to_not eq('updated description')
		end
	end
end
