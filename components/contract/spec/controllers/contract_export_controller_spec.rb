require_relative '../spec_helper'

describe ContractExportController do
  include Cmdb::CmdbTestHelper
  include GroupHelper
  include AttachmentHelper
  include Cmdb::VendorHelper

	setup :activate_authlogic

	before do
    @account.reload
		login_admin
	end

	before_all do
   Cmdb::Contract.destroy_all
        @contract_names = %w(Testing1 Testing2 Testing3 Testing4 Testing5)
        @vendors = []
        @contract_types = []
        @groups = []
        options = {field_name: 'new_dropdown', field_type: 'custom_dropdown', column_name: 'cf_str01', position: 1}
        dropdown_choices = [{value: 'first', position: 1, name: 'first'}, {value: 'second', position: 2, name: 'second'}]
        2.times do |x|
          @vendors << create_itil_vendor.id
          @contract_types << (Cmdb::ContractType.create(name: "Type_#{x}_#{Time.now.to_i}")).contract_type_id
          @groups << create_group(Account.first, { name:"test_contract_group_#{Time.now.to_i}" }).id
          Cmdb::Contract.create(name: @contract_names[x], contract_id: "contract#{x}", contract_type: @contract_types[0], vendor_id: @vendors[0], current_data_attributes:{'approver_id' => 1, 'cost' => 5783 + (x * 10), 'start_date' => Time.now, 'end_date' => Time.now + x.months }, group_id: @groups[0], description_html:'<p>hi</p>', contract_items_attributes: {'item_ids' => '' }, notify_expiry:'true', notify_before: '36', to_emails:'', created_at: Time.now - x.days)
        end
        field1 = create_custom_field_for_contract_type(Account.current.cmdb_contract_types.find_by(contract_type_id: @contract_types[1]).id, options)
        create_contract_type_custom_field_choices(field1, dropdown_choices)
        3.times do |i|
          Cmdb::Contract.create(name: @contract_names[i + 2], contract_id: "contract_number#{i}", contract_type: @contract_types[1], vendor_id: @vendors[1], current_data_attributes:{'approver_id' => 1, 'cost' => 5783 + (i * 10), 'start_date' => Time.now, 'end_date' => Time.now + i.months, 'cntr_type' => @contract_types[1] , 'custom_field' => { 'cf_new_dropdown' => 'first'} }, group_id: @groups[1], description_html:'<p>hi</p>', contract_items_attributes: {'item_ids' => '' }, notify_expiry:'true', notify_before: '36', to_emails:'', created_at: Time.now - (i + 2).days)
        end
		@module_type = "contract"
		Resque.inline = false
	end
	
	describe "#export CSV" do
		it "should display notice message after click of export" do
			post :export_csv
			flash[:info].should eql "Your contract data will be sent to your email shortly!"
		end
		it "should load all contracts after click of export" do
			post :export_csv
			response.should redirect_to cmdb_contract_filter_default_path('active')
		end
		it "should not enqueue the same csv export job twice" do
			prev_job_count = Sidekiq::Queues.jobs_by_queue["module_export"].select { |job| job["class"].eql?("Export::Base") && job["args"][0]["exporter_type"] == "contract" }.size
			params = {
				"data_hash" => "",
				"export_type" => @module_type,
				"format" => "csv"
			}
      Sidekiq::Testing.fake! do
        post :export_csv, params: params
        curr_job_count = Sidekiq::Queues.jobs_by_queue["module_export"].select { |job| job["class"].eql?("Export::Base") && job["args"][0]["exporter_type"] == "contract" }.size
        curr_job_count.should eql prev_job_count + 1
      end

		end

    it 'should export contracts along with filter conditions' do
      stub_attachment_virus_check
      Sidekiq::Testing.inline! do
        params = { export_type: @module_type, contract_filter: 'all', contract_filter_hash: ActiveSupport::JSON.encode([{condition: 'contract_type', operator: 'is_in', value: "#{@contract_types[1]}"}, {condition: 'vendor_id', operator: 'is_in', value: "#{@vendors[1]}"}, {condition: 'cmdb_contract_type_field_data.cf_str01', operator: 'is_in', value: 'first'}])}
        post :export_csv, params: params
      end
      response.should redirect_to cmdb_contract_filter_default_path('active')
      data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:contract]).last
      data_export.should_not be_nil
      data_export.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      csv_content = CloudAdapter::Storage.read(data_export.attachment.content.path, data_export.attachment.content.bucket_name, {region: PodConfig["GLOBAL_REGION"]})
      csv_array = CSV.parse(csv_content, headers: true)
      csv_array.each_with_index do |row, i|
        row['Display Name'].should be_eql @contract_names[i + 2]
      end
    end
	end
end
