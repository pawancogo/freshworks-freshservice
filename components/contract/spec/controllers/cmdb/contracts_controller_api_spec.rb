# frozen_string_literal: true
require_relative '../../spec_helper'

describe Cmdb::ContractsController do
  include Cmdb::CmdbTestHelper
  include GroupHelper
  include RolesHelper
  include AttachmentHelper
  include Cmdb::ProductHelper
  include Cmdb::VendorHelper
	include Cmdb::RedisClearHelper
	setup :activate_authlogic

	before do
		remove_total_asset_key(@account)
		@account.reload
		login_admin
		create_itil_vendor
  end

	let(:contract) { create_contract(current_data_attributes: { cost: "#{rand(500..4000)}", start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}", end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"}) }
	let(:config_item) { create_config_item }
	let(:custom_field) { create_custom_field_for_contract_type("#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]}") }

	describe "#create" do
		it "should create a Lease Contract with CI and Notification Expiry" do
			name = "#{Faker::Lorem.characters(number: 30)}"
			group = create_group(@account)
			post :create, format: 'json', params: { cmdb_contract: { name: name,
																 contract_id: "#{Faker::Lorem.characters(number: 30)}",
																 contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]}",
																 vendor_id: "#{@account.itil_vendors.first.id}",
																 group_id: group.id,
																 current_data_attributes: { approver_id: "#{@agent.id}",
																 							   cost: "#{rand(500..4000)}",
																 							   start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}",
																 							   end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"
																							 },
																 description_html: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
																 contract_items_attributes: { item_ids: "#{config_item.id}" },
																 notify_expiry: "true",
																 notify_before: "7",
																 to_emails: ["#{Faker::Internet.email}"]
																}, approval: true }
			new_contract = @account.cmdb_contracts.find_by(name: name)
			expect(response).to be_successful
			response_json = JSON.parse(response.body)
			response_json["success"].should == true
			new_contract.should be_an_instance_of Cmdb::Contract
			new_contract.group.id.should be group.id
		end

		it "should create a Maintenance Contract with attachment" do
			stub_attachment_virus_check
			name = "#{Faker::Lorem.characters(number: 30)}"
			file = { content: fixture_file_upload('index.jpeg', 'image/jpeg') }
			post :create, format: 'json', params: { cmdb_contract: { name: name,
																 contract_id: "#{Faker::Lorem.characters(number: 30)}",
																 contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance]}",
																 vendor_id: "#{@account.itil_vendors.first.id}",
																 current_data_attributes: { approver_id: "#{@agent.id}",
																 							   cost: "#{rand(500..4000)}",
																 							   start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}",
																 							   end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"
																							 },
																 description_html: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
																 contract_items_attributes: { item_ids: "" },
																 attachments: [{resource: file[:content]}],
																 notify_expiry: "true",
																 notify_before: "30",
																 to_emails: "",
																}, remove_ids: { items: "" }, approval: "false" }
			new_contract = @account.cmdb_contracts.find_by(name: name)
			expect(response).to be_successful
			response_json = JSON.parse(response.body)
			response_json["success"].should == true
		 	new_contract.should be_an_instance_of Cmdb::Contract
		 	new_contract.attachments.count.should be 1
		end

		it "should create a Software License Contract" do
			cmdb_application = Cmdb::Application.create({name: "#{Faker::Lorem.characters(number: 30)}", status_id: Cmdb::Application::STATUS_CODES.key(:managed)})
			vendor = create_itil_vendor
			name = "#{Faker::Lorem.characters(number: 30)}"
			post :create, format: 'json', params: { cmdb_contract: { name: name,
																 contract_id: "#{Faker::Lorem.characters(number: 30)}",
																 contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software]}",
																 application_id: "#{cmdb_application.id}",
																 vendor_id: "#{vendor.id}",
																 current_data_attributes: { license_count: "#{rand(1..20)}",
																 							   approver_id: "#{@agent.id}",
																 							   cost: "#{rand(500..4000)}",
																 							   start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}",
																 							   end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"
																							 },
																 license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source],
																 description_html: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
																 contract_items_attributes: { item_ids: "" },
																 notify_expiry: "false",
																 notify_before: "7",
																 to_emails: "",
																}, remove_ids: { items: "" }, approval: "false" }
			new_contract = @account.cmdb_contracts.find_by(name: name)
			expect(response).to be_successful
			response_json = JSON.parse(response.body)
			response_json["success"].should == true
		 	new_contract.should be_an_instance_of Cmdb::Contract
		end
		it "should update a custom field while creation" do
			vendor = create_itil_vendor
			name = "#{Faker::Lorem.characters(number: 30)}"
			post :create, format: 'json', params: { cmdb_contract: { name: name,
																 contract_id: "#{Faker::Lorem.characters(number: 30)}",
																 contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]}",
																 vendor_id: "#{vendor.id}",
																 current_data_attributes: { license_count: "#{rand(1..20)}",
																 							   approver_id: "#{@agent.id}",
																 							   cost: "#{rand(500..4000)}",
																 							   start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}",
																 							   end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}",
																 							   custom_field: {
																 							   		custom_field.name => "my value"
																 							   }
																							 },
																 license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source],
																 description_html: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
																 contract_items_attributes: { item_ids: "" },
																 notify_expiry: "false",
																 notify_before: "7",
																 to_emails: "",
																}, remove_ids: { items: "" }, approval: "false" }
			new_contract = @account.cmdb_contracts.find_by(name: name)
			expect(response).to be_successful
			response_json = JSON.parse(response.body)
			response_json["success"].should == true
		 	new_contract.should be_an_instance_of Cmdb::Contract
		 	new_contract.current_data.custom_field[custom_field.name].should == "my value"
		end
		it "should fail on application id not valid for non-software contracts" do
			cmdb_application = Cmdb::Application.create({name: "#{Faker::Lorem.characters(number: 30)}", status_id: Cmdb::Application::STATUS_CODES.key(:managed)})
			vendor = create_itil_vendor
			name = "#{Faker::Lorem.characters(number: 30)}"
			post :create, format: 'json', params: { cmdb_contract: { name: name,
																 contract_id: "#{Faker::Lorem.characters(number: 30)}",
																 contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]}",
																 application_id: "#{cmdb_application.id}",
																 vendor_id: "#{vendor.id}",
																 current_data_attributes: { license_count: "#{rand(1..20)}",
																 							   approver_id: "#{@agent.id}",
																 							   cost: "#{rand(500..4000)}",
																 							   start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}",
																 							   end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"
																							 },
																 license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source],
																 description_html: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
																 contract_items_attributes: { item_ids: "" },
																 notify_expiry: "false",
																 notify_before: "7",
																 to_emails: "",
																}, remove_ids: { items: "" }, approval: "false" }
			expect(response).to be_successful
			response_json = JSON.parse(response.body)
			response_json["success"].should == false
			response_json["errors"].should include(I18n.t('cmdb.contract.no_application_id'))
		end
		it "should fail on invalid start date and end date" do
      new_vendor = create_itil_vendor
      product = create_itil_product({}, new_vendor.id)
			product_vendor = product.product_vendors.first
			name = "#{Faker::Lorem.characters(number: 30)}"
			post :create, format: 'json', params: { cmdb_contract: { name: name,
																 contract_id: "#{Faker::Lorem.characters(number: 30)}",
																 contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]}",
																 vendor_id: "#{product_vendor.vendor_id}",
																 current_data_attributes: { license_count: "#{rand(1..20)}",
																 							   approver_id: "#{@agent.id}",
																 							   cost: "#{rand(500..4000)}",
																 							   start_date: "#{(Time.zone.today + 7.days).strftime("%Y/%m/%d")}",
																 							   end_date: "#{Time.zone.today.strftime("%Y/%m/%d")}"
																							 },
																 license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source],
																 description_html: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
																 contract_items_attributes: { item_ids: "" },
																 notify_expiry: "false",
																 notify_before: "7",
																 to_emails: "",
																}, remove_ids: { items: "" }, approval: "false" }
			expect(response).to be_successful
			response_json = JSON.parse(response.body)
			response_json["success"].should == false
			response_json["errors"].should include(I18n.t('cmdb.contract.duration_error'))
		end

		it "should set default start_date and end_date" do
			cmdb_application = Cmdb::Application.create({name: "#{Faker::Lorem.characters(number: 30)}", status_id: Cmdb::Application::STATUS_CODES.key(:managed)})
			vendor = create_itil_vendor
			name = "#{Faker::Lorem.characters(number: 30)}"
			post :create, format: 'json', params: { cmdb_contract: { name: name,
																 contract_id: "#{Faker::Lorem.characters(number: 30)}",
																 contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software]}",
																 application_id: "#{cmdb_application.id}",
																 vendor_id: "#{vendor.id}",
																 current_data_attributes: { license_count: "#{rand(1..20)}",
																 							   approver_id: "#{@agent.id}",
																 							   cost: "#{rand(500..4000)}",
																 							   start_date: "",
																 							   end_date: ""
																							 },
																 license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source],
																 description_html: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
																 contract_items_attributes: { item_ids: "" },
																 notify_expiry: "false",
																 notify_before: "7",
																 to_emails: "",
																}, remove_ids: { items: "" }, approval: "false" }
			new_contract = @account.cmdb_contracts.find_by(name: name)
			new_contract.should_not be nil
			expect(response).to be_successful
			response_json = JSON.parse(response.body)
			response_json["success"].should == true
			response.body.should =~ /#{name}/
		end

		it "should fail on invalid group id" do
			name = "#{Faker::Lorem.characters(number: 30)}"
			vendor = create_itil_vendor
			post :create, format: 'json', params: { cmdb_contract: { name: name,
																 contract_id: "#{Faker::Lorem.characters(number: 30)}",
																 contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]}",
																 vendor_id: "#{vendor.id}",
																 group_id: 0,
																 current_data_attributes: { license_count: "#{rand(1..20)}",
																 							   approver_id: "#{@agent.id}",
																 							   cost: "#{rand(500..4000)}",
																 							   start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}",
																 							   end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"
																							 },
																 license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source],
																 description_html: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
																 contract_items_attributes: { item_ids: "" },
																 notify_expiry: "false",
																 notify_before: "7",
																 to_emails: "",
																} }
			expect(response).to be_successful
			response_json = JSON.parse(response.body)
			expect(response_json["success"]).to be_eql(false)
			expect(response_json["errors"]).to include(I18n.t('cmdb.contract.invalid_group_id'))
		end
	end

	describe "#show" do
		it "should go to the Show page" do
			get :show, format: 'json', params: { id: contract.display_id }
			expect(response).to be_successful
			response.body.should =~ /#{contract.name}/
		end

		it "should give the associated asset's display_id" do
			contract.contract_items.build({item_id: config_item.id}).save
			get :show, format: 'json', params: { id: contract.display_id }
			expect(response).to be_successful
			expect(JSON.parse(response.body)["contract"]["asset_ids"][0]).to be_eql(config_item.display_id)
		end
	end

	describe "#update" do
		it "should Update a Contract" do
			group = create_group(@account)
			put :update, format: 'json', params: { cmdb_contract: { name: "Edited Name",
																contract_id: "#{Faker::Lorem.characters(number: 30)}",
																contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]}",
																vendor_id: "#{@account.itil_vendors.first.id}",
																group_id: group.id,
																current_data_attributes: {
																							  id: contract.current_data.id,
																							  approver_id: "#{@agent.id}",
																 							  cost: "#{rand(500..4000)}",
																 							  start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}",
																 							  end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"
																							 },
																description_html: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
																contract_items_attributes: { item_ids: "#{config_item.id}" },
																notify_expiry: "true",
																notify_before: "7",
																to_emails: ["#{Faker::Internet.email}"]
																}, remove_ids: { items: "" }, id: contract.display_id, approval: false }
			expect(response).to be_successful
			response_json = JSON.parse(response.body)
			response_json["success"].should == true
			contract.reload
			contract.name.should be_eql("Edited Name")
			contract.group.id.should be_eql(group.id)
		end
		it "update should fail on contract type change" do
			put :update, format: 'json', params: { cmdb_contract: { name: "Edited Name",
																contract_id: "#{Faker::Lorem.characters(number: 30)}",
																contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance]}",
																vendor_id: "#{@account.itil_vendors.first.id}",
																current_data_attributes: {
																							  id: contract.current_data.id,
																							  approver_id: "#{@agent.id}",
																 							  cost: "#{rand(500..4000)}",
																 							  start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}",
																 							  end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"
																							 },
																description_html: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
																contract_items_attributes: { item_ids: "#{config_item.id}" },
																notify_expiry: "true",
																notify_before: "7",
																to_emails: ["#{Faker::Internet.email}"]
																}, remove_ids: { items: "" }, id: contract.display_id, approval: false }
			expect(response).to be_successful
			response_json = JSON.parse(response.body)
			response_json["success"].should == false
			response_json["errors"].should include(I18n.t('cmdb.contract.invalid_contract_type'))
		end

		it "update should fail on invalid group id" do
			put :update, format: 'json', params: { cmdb_contract: { name: "Edited Name",
																contract_id: "#{Faker::Lorem.characters(number: 30)}",
																contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]}",
																vendor_id: "#{@account.itil_vendors.first.id}",
																group_id: 0,
																current_data_attributes: {
																							  id: contract.current_data.id,
																							  approver_id: "#{@agent.id}",
																 							  cost: "#{rand(500..4000)}",
																 							  start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}",
																 							  end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"
																							 },
																description_html: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
																contract_items_attributes: { item_ids: "#{config_item.id}" },
																notify_expiry: "true",
																notify_before: "7",
																to_emails: ["#{Faker::Internet.email}"]
																}, remove_ids: { items: "" }, id: contract.display_id, approval: false }
			expect(response).to be_successful
			response_json = JSON.parse(response.body)
			response_json["success"].should == false
			response_json["errors"].should include(I18n.t('cmdb.contract.invalid_group_id'))
		end

		it "should update the contract for global scope user" do
			global_role = create_role({name: Faker::Name.name, privilege_list: %w[view_contracts manage_contracts], modules_scope: {"contracts_scope" => "17"}})
			new_agent = add_agent(@account, {role_ids: [global_role.id], active: true})
			log_in(new_agent)
			contract_group = create_group(@account)
			temp_contract = create_contract(status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], current_data_attributes: {  cost: "#{rand(500..4000)}", start_date: "#{Date.yesterday.strftime("%Y/%m/%d")}", end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"}, group_id: contract_group.id)
			put :update, format: 'json', params: { cmdb_contract: { name: "Updated Name",
																contract_id: "#{Faker::Lorem.characters(number: 30)}",
																contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]}",
																vendor_id: "#{@account.itil_vendors.first.id}",
																group_id: temp_contract.group_id,
																current_data_attributes: {
																							  id: contract.current_data.id,
																							  approver_id: "#{@agent.id}",
																 							  cost: "#{rand(500..4000)}",
																 							  start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}",
																 							  end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"
																							 },
																description_html: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
																contract_items_attributes: { item_ids: "#{config_item.id}" },
																notify_expiry: "true",
																notify_before: "7",
																to_emails: ["#{Faker::Internet.email}"]
																}, remove_ids: { items: "" }, id: temp_contract.display_id, approval: false }
			expect(response).to be_successful
			response_json = JSON.parse(response.body)
			response_json["success"].should == true
			temp_contract.reload
			temp_contract.name.should be_eql("Updated Name")
			new_agent.destroy
			RoleDeleteService.new({role_obj: global_role}).call
			contract_group.destroy
			temp_contract.destroy
		end
	end

	describe "#submit for approval" do
		it "should submit a Contract for Approval" do
			put :submit_for_approval, format: 'json', params: { id: contract.display_id }
			expect(response).to be_successful
			response_json = JSON.parse(response.body)
			response_json["success"].should == true
			contract.reload.status.should == Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending]
		end
	end

	describe "#approve" do
		it "should approve a Contract" do
			contract.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending]
			contract.save
			put :approve, format: 'json', params: { id: contract.display_id }
			expect(response).to be_successful
			response_json = JSON.parse(response.body)
			response_json["success"].should == true
			contract.reload.status.should == Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active]
		end
	end

	describe "#reject" do
		it "should Reject a Contract" do
			contract.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending]
			contract.save
			put :reject, format: 'json', params: { id: contract.display_id, cmdb_contract: { comments: "#{Faker::Lorem.sentence(word_count: 3)}" } }
			expect(response).to be_successful
			response_json = JSON.parse(response.body)
			response_json["success"].should == true
			contract.reload.status.should == Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:rejected]
		end
	end

	describe "#index" do
		it "should list all Active Contracts" do
			cntr = create_contract(status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], current_data_attributes: {  cost: "#{rand(500..4000)}", start_date: "#{Date.yesterday.strftime("%Y/%m/%d")}", end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"})
			get :index, format: 'json', params: { filter_name: "active" }
			assigns[:contracts].each do |contract|
				response.body.should =~ /#{contract.name}/
				contract.status.should == Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active]
			end
			response.body.should =~ /#{cntr.name}/
		end

		it "should list all Expired Contracts" do
			cntr = create_contract(status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:expired], current_data_attributes: {  cost: "#{rand(500..4000)}", start_date: "#{Date.yesterday.strftime("%Y/%m/%d")}", end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"})
			get :index, format: 'json', params: { filter_name: "expired" }
			assigns[:contracts].each do |contract|
				response.body.should =~ /#{contract.name}/
				contract.status.should == Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:expired]
			end
			response.body.should =~ /#{cntr.name}/
		end

		it "should list All Contracts" do
			cntr = create_contract(status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], current_data_attributes: {  cost: "#{rand(500..4000)}", start_date: "#{Date.yesterday.strftime("%Y/%m/%d")}", end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"})
			get :index, format: 'json', params: { filter_name: "all" }
			assigns[:contracts].each do |contract|
				response.body.should =~ /#{contract.name}/
			end
			response.body.should =~ /#{cntr.name}/
		end

		it "should list All lease Contracts" do
			cntr = create_contract(status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], current_data_attributes: {  cost: "#{rand(500..4000)}", start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}", end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"})
			get :index, format: 'json', params: { filter_name: "lease" }
			assigns[:contracts].each do |contract|
				response.body.should =~ /#{contract.name}/
				contract.contract_type.should == Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]
			end
			response.body.should =~ /#{cntr.name}/
		end

		it "should list All maintenance Contracts" do
			cntr = create_contract(status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance], current_data_attributes: {  cost: "#{rand(500..4000)}", start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}", end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"})
			get :index, format: 'json', params: { filter_name: "maintenance" }
			assigns[:contracts].each do |contract|
				response.body.should =~ /#{contract.name}/
				contract.contract_type.should == Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance]
			end
			response.body.should =~ /#{cntr.name}/
		end

		it "should list All software Contracts" do
			cmdb_application = Cmdb::Application.create({name: "#{Faker::Lorem.characters(number: 30)}", status_id: Cmdb::Application::STATUS_CODES.key(:managed)})
			vendor = create_itil_vendor
			cntr = create_contract(status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source] , application_id: "#{cmdb_application.id}", vendor_id: "#{vendor.id}", current_data_attributes: {   license_count: 900,  cost: "#{rand(500..4000)}", start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}", end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"})
			get :index, format: 'json', params: { filter_name: "software_license" }
			assigns[:contracts].each do |contract|
				response.body.should =~ /#{contract.name}/
				contract.contract_type.should == Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software]
			end
			response.body.should =~ /#{cntr.name}/
		end

		it "should list All Warranty Contracts" do
			cntr = create_contract(status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:warranty], current_data_attributes: {  cost: "#{rand(500..4000)}", start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}", end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"})
			get :index, format: 'json', params: { filter_name: "warranty" }
			assigns[:contracts].each do |contract|
				response.body.should =~ /#{contract.name}/
				contract.contract_type.should == Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:warranty]
			end
			response.body.should =~ /#{cntr.name}/
		end
		it "should list all contract based on expiry range" do
			pastcntr = create_contract(status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], current_data_attributes: {  cost: "#{rand(500..4000)}", start_date: "2015/01/01", end_date: "2017/01/01"})
			futurecntr = create_contract(status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], current_data_attributes: {  cost: "#{rand(500..4000)}", start_date: "2016/09/01", end_date: "2020/01/01"})
			get :index, format: 'json', params: { filter_name: "expiry_range", start_date: "2014/01/01", end_date: "2018/01/01" }
			start_date = DateTime.parse("2014/01/01").beginning_of_day
			end_date = DateTime.parse("2018/01/01").end_of_day
			assigns[:contracts].each do |contract|
				response.body.should =~ /#{contract.name}/
				contract.end_date.should >= start_date
				contract.end_date.should <= end_date
			end
			response.body.should =~ /#{pastcntr.name}/
			response.body.should_not =~ /#{futurecntr.name}/
		end
	end

end
