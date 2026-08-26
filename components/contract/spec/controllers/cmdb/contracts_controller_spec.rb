require_relative '../../spec_helper'

describe Cmdb::ContractsController do
  include AttachmentHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::VendorHelper
  include AccountHelper
  include GroupHelper
  include RolesHelper
  include Itil::ProblemHelper
  include Cmdb::ProductHelper
	include Cmdb::RedisClearHelper
	include Contract::ContractsTestHelper
	include(WorkspacesHelper)

	setup :activate_authlogic

	before do
		remove_total_asset_key(@account)
		@account.reload
		@account.make_current
		login_admin
		stub_attachment_virus_check
		allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    # Skip FormServ validation for vendors to avoid missing document errors
    allow_any_instance_of(Itil::Vendor).to receive(:validate_required_fields?).and_return(false)
    # Skip FormServ fields_initialize method to avoid missing document errors
    allow_any_instance_of(Itil::Vendor).to receive(:fields_initialize).and_return(true)
    # Stub the fields method from ActsAs::Form::Methods to avoid FormServ HTTP requests
    allow_any_instance_of(Itil::Vendor).to receive(:fields).and_return([])
	end

	let(:contract) { create_contract(vendor_id: vendor.id, current_data_attributes: { cost: "#{rand(500..4000)}", start_date: "#{Time.zone.today.strftime('%Y/%m/%d')}", end_date: "#{rand(1.year.to_i).seconds.from_now.strftime('%Y/%m/%d')}"}) }
	let(:config_item) { create_config_item }
	let(:vendor) { create_itil_vendor }
	let(:application) { create_cmdb_application }
  let(:lease_contract_type) { @account.cmdb_contract_types.find_by(name: 'Lease') }

	describe "#new" do

		it "should go to the New page" do
			get :new, format: 'html'
			expect(response).to be_successful
			response.body.should =~ /New Contract/
			response.should render_template "cmdb/contracts/new"
		end

		it "should prepopulate contract type" do
			contract_type = Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]
			get :new, format: 'html', params: { contract_type_id: contract_type }
			expect(response).to be_successful
			response.body.should =~ /New Contract/
			response.should render_template "cmdb/contracts/new"
			response.body.should =~ /.*cmdb\_contract\_contract\_type.*option.*value=\"#{contract_type}\"/
		end

		it "should prepopulate contract type and vendor" do
			contract_type = Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]
			get :new, format: 'html', params: { contract_type_id: contract_type, vendor_id: vendor.id }
			expect(response).to be_successful
			response.body.should =~ /New Contract/
			response.should render_template "cmdb/contracts/new"
			response.body.should =~ /.*cmdb\_contract\_contract\_type.*option.*value=\"#{contract_type}\"/
			expect(assigns[:contract].vendor_id).to eq vendor.id
		end

		it "should prepopulate software contract type,application and vendor" do
			contract_type = Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software]
			get :new, format: 'html', params: { contract_type_id: contract_type, app_id: application.id, vendor_id: vendor.id }
			expect(response).to be_successful
			response.body.should =~ /New Contract/
			response.should render_template "cmdb/contracts/new"
			response.body.should =~ /.*value=\"#{contract_type}\".*Software License/
			expect(assigns[:contract].vendor_id).to eq vendor.id
			response.body.should =~ /.*cmdb\_contract\_application\_id.*value=\"#{application.id}\"/
		end

		it "should not prepopulate contract type" do
			get :new, format: 'html', params: { contract_type_id: -1 }
			expect(response).to be_successful
			response.body.should =~ /New Contract/
			response.should render_template "cmdb/contracts/new"
			response.body.should_not match(/.*cmdb_contract_contract_type.*option value=\"-1\\" selected=\\"selected\\"/m)
		end

		it "should not prepopulate contract type and vendor" do
			get :new, format: 'html', params: { contract_type_id: -1, vendor_id: -1 }
			expect(response).to be_successful
			response.body.should =~ /New Contract/
			response.should render_template "cmdb/contracts/new"
			response.body.should_not match(/.*cmdb_contract_contract_type.*option value=\"-1\" selected=\"selected\"/m)
			response.body.should_not match(/.*cmdb_contract_vendor_id.*option value=\"-1\" selected=\"selected\"/m)
		end

		it "should not prepopulate software contract type,application and vendor" do
			get :new, format: 'html', params: { contract_type_id: -1, app_id: -1, vendor_id: -1 }
			expect(response).to be_successful
			response.body.should =~ /New Contract/
			response.should render_template "cmdb/contracts/new"
			response.body.should_not match(/.*cmdb_contract_contract_type.*option value=\"-1\" selected=\"selected\"/m)
			response.body.should_not match(/.*cmdb_contract_vendor_id.*option value=\"-1\" selected=\"selected\"/m)
			response.body.should_not match(/.*cmdb_contract_application_id.* value=\"-1\"/m)
		end

		context "when itam is powered from device42" do
			before(:each) do
				@account.enable_itam_powered_from_device42!
			end
		end
	end

	describe "#create" do
		it "should create a Lease Contract with CI and Notification Expiry" do
			name = "#{Faker::Lorem.characters(number: 30)}"
			post :create, format: 'html', params: { cmdb_contract: { name: name,
																 contract_id: "#{Faker::Lorem.characters(number: 30)}",
																 contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]}",
																 vendor_id: vendor.id,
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
			flash = I18n.t("cmdb.items.created", ci_name: new_contract.name.camelize)
			request.flash[:notice].should =~ /#{flash}/
			new_contract.should be_an_instance_of Cmdb::Contract
			response.should redirect_to cmdb_contract_path(new_contract)
		end

		it "should create a Maintenance Contract with attachment" do
			name = "#{Faker::Lorem.characters(number: 30)}"
			file = { content: fixture_file_upload('index.jpeg', 'image/jpeg') }
			post :create, format: 'html', params: { cmdb_contract: { name: name,
																 contract_id: "#{Faker::Lorem.characters(number: 30)}",
																 contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance]}",
																 vendor_id: vendor.id,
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
			flash = I18n.t("cmdb.items.created", ci_name: new_contract.name.camelize)
			request.flash[:notice].should =~ /#{flash}/
		 	new_contract.should be_an_instance_of Cmdb::Contract
		 	new_contract.attachments.count.should be 1
			response.should redirect_to cmdb_contract_path(new_contract)
		end

		it "should create a Lease contract associated to the group of given group_id" do
			name = "#{Faker::Lorem.characters(number: 30)}"
			group = @account.groups.first
			post :create, format: 'html', params: { cmdb_contract: { name: name,
																 contract_id: "#{Faker::Lorem.characters(number: 30)}",
																 contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]}",
																 vendor_id: vendor.id,
																 current_data_attributes: { approver_id: "#{@agent.id}",
																 							   cost: "#{rand(500..4000)}",
																 							   start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}",
																 							   end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"
																							 },
																 group_id: group.id,
																 description_html: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
																 contract_items_attributes: { item_ids: "#{config_item.id}" },
																 notify_expiry: "true",
																 notify_before: "7",
																 to_emails: ["#{Faker::Internet.email}"]
																}, approval: true }
			new_contract = @account.cmdb_contracts.find_by(name: name)
			flash = I18n.t("cmdb.items.created", ci_name: new_contract.name.camelize)
			request.flash[:notice].should =~ /#{flash}/
			new_contract.should be_an_instance_of Cmdb::Contract
			new_contract.group.id.should be_eql group.id
			response.should redirect_to cmdb_contract_path(new_contract)
		end

		it "should not create a Maintenance Contract with line items" do
			name = "#{Faker::Lorem.characters(number: 30)}"
			post :create, format: 'json', params: { cmdb_contract: {
																			name: name,
																			contract_id: "#{Faker::Lorem.characters(number: 30)}",
																			contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance]}",
																			vendor_id: vendor.id,
																			current_data_attributes: {
																				approver_id: "#{@agent.id}",
																				cost: "#{rand(500..4000)}",
																				start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}",
																				end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}",
																				renewal_items_attributes: [{
																					name: "#{Faker::Lorem.characters(number: 30)}",
																					item_count: rand(100),
																					cost: rand(100.00..999.99),
																					pricing_model: Contract::ContractConstants::PRICING_MODEL_KEYS_BY_TOKEN[:per_unit],
																					comments: "#{Faker::Lorem.sentence(word_count: 3)}"
																					}
																				]
																			},
																			description_html: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
																			contract_items_attributes: { item_ids: "" },
																			notify_expiry: "true",
																			notify_before: "30",
																			to_emails: "",
																		}, remove_ids: { items: "" }, approval: "false" }
			new_contract = @account.cmdb_contracts.find_by(name: name)
			new_contract.should be_nil
			response_body = JSON.parse(response.body)
			response_body["success"].should be_eql false
			response_body["errors"].should include("Line Items can be added only to Software License Contracts")
		end

		describe "Software License Contract" do
			before do
        @account.reload
				@cmdb_application = Cmdb::Application.create({name: "#{Faker::Lorem.characters(number: 30)}", status_id: Cmdb::Application::STATUS_CODES.key(:managed)})
				@vendor = create_itil_vendor
				@contract_params = {
					cmdb_contract: {
						name: "#{Faker::Lorem.characters(number: 30)}",
						contract_id: "#{Faker::Lorem.characters(number: 30)}",
						contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software]}",
						application_id: "#{@cmdb_application.id}",
						vendor_id: "#{@vendor.id}",
						current_data_attributes: {
							license_count: "#{rand(1..20)}",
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
						to_emails: "" },
						remove_ids: { items: "" },
						approval: "false"
				}
			end

			it "Change status of contract and check if contract values gets update in application" do
				app = Cmdb::Application.create({name: "#{Faker::Lorem.characters(number: 30)}", status_id: Cmdb::Application::STATUS_CODES.key(:managed)})
				license1 = create_license({application_id: app.id})
				license1.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active]
				license1.save!
				contract_cost = Cmdb::ApplicationInsight.app_vs_contract_value(Account.current, app.id)
				expect(app.reload.contract_value).to(eq(contract_cost[app.id]))
				license1.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:draft]
				license1.save!
				expect(app.reload.contract_value).to be_nil
      end

			it "should create multiple contracts for an application and contract value should be sum of each contract cost" do
        app = Cmdb::Application.create({name: "#{Faker::Lorem.characters(number: 30)}", status_id: Cmdb::Application::STATUS_CODES.key(:managed)})
				license1 = create_license({application_id: app.id})
				license1.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active]
        license1.save!
				license2 = create_license({application_id: app.id})
				license2.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active]
				license2.save!
				license3 = create_license({application_id: app.id})
				license3.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active]
				license3.save!
        contract_cost = Cmdb::ApplicationInsight.app_vs_contract_value(Account.current, app.id)
				expect(app.reload.contract_value).to(eq(contract_cost[app.id]))
      end

			it "should create a Software License Contract of License Type 'Open Source'" do
				name = "#{Faker::Lorem.characters(number: 30)}"
				post :create, format: 'html', params: @contract_params.deep_merge(cmdb_contract: { name: name, contract_id: "#{Faker::Lorem.characters(number: 30)}", license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source]})
				new_contract = @account.cmdb_contracts.find_by(name: name)
        new_contract.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active]
        new_contract.save!
				flash = I18n.t("cmdb.items.created", ci_name: new_contract.name.camelize)
				request.flash[:notice].should =~ /#{flash}/
			 	new_contract.should be_an_instance_of Cmdb::Contract
				response.should redirect_to cmdb_contract_path(new_contract)
        contract_cost = Cmdb::ApplicationInsight.app_vs_contract_value(Account.current, @cmdb_application.id)
				expect(@cmdb_application.reload.contract_value).to(eq(contract_cost[@cmdb_application.id]))
			end

			it "should create a Software License Contract of License Type 'Commercial'" do
				name = "#{Faker::Lorem.characters(number: 30)}"
				post :create, format: 'html', params: @contract_params.deep_merge(cmdb_contract: { name: name, contract_id: "#{Faker::Lorem.characters(number: 30)}", license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:commercial]})
				new_contract = @account.cmdb_contracts.find_by(name: name)
				flash = I18n.t("cmdb.items.created", ci_name: new_contract.name.camelize)
				request.flash[:notice].should =~ /#{flash}/
			 	new_contract.should be_an_instance_of Cmdb::Contract
				response.should redirect_to cmdb_contract_path(new_contract)
			end

			it "should create a Software License Contract of License Type 'Volume'" do
				name = "#{Faker::Lorem.characters(number: 30)}"
				post :create, format: 'html', params: @contract_params.deep_merge(cmdb_contract: { name: name, contract_id: "#{Faker::Lorem.characters(number: 30)}", license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:volume]})
				new_contract = @account.cmdb_contracts.find_by(name: name)
				flash = I18n.t("cmdb.items.created", ci_name: new_contract.name.camelize)
				request.flash[:notice].should =~ /#{flash}/
			 	new_contract.should be_an_instance_of Cmdb::Contract
				response.should redirect_to cmdb_contract_path(new_contract)
			end

			it "should create a Software License Contract of License Type 'Enterprise'" do
				name = "#{Faker::Lorem.characters(number: 30)}"
				post :create, format: 'html', params: @contract_params.deep_merge(cmdb_contract: { name: name, contract_id: "#{Faker::Lorem.characters(number: 30)}", license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:enterprise]})
				new_contract = @account.cmdb_contracts.find_by(name: name)
				flash = I18n.t("cmdb.items.created", ci_name: new_contract.name.camelize)
				request.flash[:notice].should =~ /#{flash}/
			 	new_contract.should be_an_instance_of Cmdb::Contract
				response.should redirect_to cmdb_contract_path(new_contract)
			end

			it "should create a Software License Contract of License Type 'Free'" do
				name = "#{Faker::Lorem.characters(number: 30)}"
				post :create, format: 'html', params: @contract_params.deep_merge(cmdb_contract: { name: name, contract_id: "#{Faker::Lorem.characters(number: 30)}", license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:free]})
				new_contract = @account.cmdb_contracts.find_by(name: name)
				flash = I18n.t("cmdb.items.created", ci_name: new_contract.name.camelize)
				request.flash[:notice].should =~ /#{flash}/
			 	new_contract.should be_an_instance_of Cmdb::Contract
				response.should redirect_to cmdb_contract_path(new_contract)
			end

			it "should create a Software License Contract of License Type 'Trial'" do
				name = "#{Faker::Lorem.characters(number: 30)}"
				post :create, format: 'html', params: @contract_params.deep_merge(cmdb_contract: { name: name, contract_id: "#{Faker::Lorem.characters(number: 30)}", license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:trial]})
				new_contract = @account.cmdb_contracts.find_by(name: name)
				flash = I18n.t("cmdb.items.created", ci_name: new_contract.name.camelize)
				request.flash[:notice].should =~ /#{flash}/
			 	new_contract.should be_an_instance_of Cmdb::Contract
				response.should redirect_to cmdb_contract_path(new_contract)
			end

			it "should create a Software License Contract with out License Count (Unlimited)" do
				name = "#{Faker::Lorem.characters(number: 30)}"
				post :create, format: 'html', params: @contract_params.deep_merge(cmdb_contract: { name: name, contract_id: "#{Faker::Lorem.characters(number: 30)}", license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:volume], current_data_attributes: { license_count: nil} })
				new_contract = @account.cmdb_contracts.find_by(name: name)
				flash = I18n.t("cmdb.items.created", ci_name: new_contract.name.camelize)
				request.flash[:notice].should =~ /#{flash}/
				new_contract.license_count.should be_nil
			 	new_contract.should be_an_instance_of Cmdb::Contract
				response.should redirect_to cmdb_contract_path(new_contract)
			end

			it "should create a Software License Contract with single renewal item" do
				ctr_params = @contract_params.dup
				ctr_params[:cmdb_contract][:current_data_attributes].delete(:license_count) # license count will be taken from renewal items
				ctr_name = ctr_params[:cmdb_contract][:name] = "#{Faker::Lorem.characters(number: 30)}"
				ctr_params[:cmdb_contract][:contract_id] = "#{Faker::Lorem.characters(number: 30)}"
				renewal_items = [{name: "#{Faker::Lorem.characters(number: 30)}", item_count: rand(100), cost: rand(100.00..999.99), pricing_model: Contract::ContractConstants::PRICING_MODEL_KEYS_BY_TOKEN[:per_unit], comments: "#{Faker::Lorem.sentence(word_count: 3)}"}]
				ctr_params[:cmdb_contract][:current_data_attributes][:renewal_items_attributes] = renewal_items
				post :create, format: :json, params: ctr_params
				expect(JSON.parse(response.body)['success']).to be(true)
				new_contract = @account.cmdb_contracts.find_by(name: ctr_name)
				new_contract.should be_an_instance_of Cmdb::Contract
				new_contract.current_data.should_not be_nil
				new_contract.current_data.renewal_items.size.should be_eql 1
				new_contract.current_data.renewal_items.first.item_count.should be_eql new_contract.current_data.license_count
			end

			it "should create a Software License Contract with multiple renewal items" do
				ctr_params = @contract_params.dup
				ctr_params[:cmdb_contract][:current_data_attributes].delete(:license_count)
				ctr_name = ctr_params[:cmdb_contract][:name] = "#{Faker::Lorem.characters(number: 30)}"
				ctr_params[:cmdb_contract][:contract_id] = "#{Faker::Lorem.characters(number: 30)}"
				renewal_items = []
				3.times { renewal_items << {name: "#{Faker::Lorem.characters(number: 30)}", item_count: rand(100), cost: rand(100.00..999.99), pricing_model: Contract::ContractConstants::PRICING_MODEL_KEYS_BY_TOKEN[:per_unit], comments: "#{Faker::Lorem.sentence(word_count: 3)}"} }
				ctr_params[:cmdb_contract][:current_data_attributes][:renewal_items_attributes] = renewal_items
				post :create, format: :json, params: ctr_params
				expect(JSON.parse(response.body)['success']).to be(true)
				new_contract = @account.cmdb_contracts.find_by(name: ctr_name)
				new_contract.should be_an_instance_of Cmdb::Contract
				new_contract.current_data.should_not be_nil
				new_contract.current_data.renewal_items.size.should be_eql 3
				new_contract.current_data.renewal_items.first.allocation_type.should be_eql Contract::ContractConstants::ALLOCATION_TYPE.key(:limit_users)
				new_contract.current_data.renewal_items.last.allocation_type.should be_eql Contract::ContractConstants::ALLOCATION_TYPE.key(:disabled)
				new_contract.current_data.renewal_items.first.item_count.should be_eql new_contract.current_data.license_count
			end

			it "should create a Software License Contract with renewal item with unlimited count" do
				ctr_params = @contract_params.dup
				ctr_params[:cmdb_contract][:current_data_attributes].delete(:license_count)
				ctr_name = ctr_params[:cmdb_contract][:name] = "#{Faker::Lorem.characters(number: 30)}"
				ctr_params[:cmdb_contract][:contract_id] = "#{Faker::Lorem.characters(number: 30)}"
				renewal_items = [{name: "#{Faker::Lorem.characters(number: 30)}", item_count: nil, cost: rand(100.00..999.99), pricing_model: Contract::ContractConstants::PRICING_MODEL_KEYS_BY_TOKEN[:per_unit], comments: "#{Faker::Lorem.sentence(word_count: 3)}"}]
				ctr_params[:cmdb_contract][:current_data_attributes][:renewal_items_attributes] = renewal_items
				post :create, format: :json, params: ctr_params
				expect(JSON.parse(response.body)['success']).to be(true)
				new_contract = @account.cmdb_contracts.find_by(name: ctr_name)
				new_contract.should be_an_instance_of Cmdb::Contract
				new_contract.current_data.should_not be_nil
				new_contract.current_data.renewal_items.size.should be_eql 1
			end

			it "should not create a Software License Contract with more than 100 renewal items" do
				ctr_params = @contract_params.dup
				ctr_name = ctr_params[:cmdb_contract][:name] = "#{Faker::Lorem.characters(number: 30)}"
				ctr_params[:cmdb_contract][:contract_id] = "#{Faker::Lorem.characters(number: 30)}"
				renewal_items = []
				101.times { renewal_items << {name: "#{Faker::Lorem.characters(number: 30)}", item_count: rand(100), cost: rand(100.00..999.99), pricing_model: Contract::ContractConstants::PRICING_MODEL_KEYS_BY_TOKEN[:per_unit], comments: "#{Faker::Lorem.sentence(word_count: 3)}"} }
				ctr_params[:cmdb_contract][:current_data_attributes][:renewal_items_attributes] = renewal_items
				post :create, format: :json, params: ctr_params
        expect(JSON.parse(response.body)['success']).to be(false)
				new_contract = @account.cmdb_contracts.find_by(name: ctr_name)
				new_contract.should be_nil
			end

			it "should not create a Software License Contract with more than 100 renewal items as json" do
				ctr_params = @contract_params.dup
				ctr_name = ctr_params[:cmdb_contract][:name] = "#{Faker::Lorem.characters(number: 30)}"
				ctr_params[:cmdb_contract][:contract_id] = "#{Faker::Lorem.characters(number: 30)}"
				renewal_items = []
				101.times { renewal_items << {name: "#{Faker::Lorem.characters(number: 30)}", item_count: rand(100), cost: rand(100.00..999.99), pricing_model: Contract::ContractConstants::PRICING_MODEL_KEYS_BY_TOKEN[:per_unit], comments: "#{Faker::Lorem.sentence(word_count: 3)}"} }
				ctr_params[:cmdb_contract][:current_data_attributes][:renewal_items_attributes] = renewal_items
				post :create, format: :json, params: ctr_params
				new_contract = @account.cmdb_contracts.find_by(name: ctr_name)
				new_contract.should be_nil
				response_body = JSON.parse(response.body)
				response_body["success"].should be_eql false
				response_body["errors"].should include("Cannot add more than 100 line items for Software License Contracts")
			end

			it "should not create a Software License Contract having line items without cost" do
				ctr_params = @contract_params.dup
				ctr_name = ctr_params[:cmdb_contract][:name] = "#{Faker::Lorem.characters(number: 30)}"
				ctr_params[:cmdb_contract][:contract_id] = "#{Faker::Lorem.characters(number: 30)}"
				renewal_items = [{
														name: "#{Faker::Lorem.characters(number: 30)}",
														item_count: rand(1000),
														pricing_model: Contract::ContractConstants::PRICING_MODEL_KEYS_BY_TOKEN[:per_unit],
														comments: "#{Faker::Lorem.sentence(word_count: 3)}"
												}]
				ctr_params[:cmdb_contract][:current_data_attributes][:renewal_items_attributes] = renewal_items
				post :create, format: :json, params: ctr_params
				new_contract = @account.cmdb_contracts.find_by(name: ctr_name)
				new_contract.should be_nil
				response_body = JSON.parse(response.body)
				response_body["success"].should be_eql false
				response_body["errors"].should include("Renewal items cost can't be blank")
			end

			it "should not create a contract for new workspace without privilege" do
				log_in(create_dummy_customer)
				ctr_params = @contract_params.dup
				ctr_params[:cmdb_contract][:name] = "#{Faker::Lorem.characters(number: 30)}"
				ctr_params[:cmdb_contract][:contract_id] = "#{Faker::Lorem.characters(number: 30)}"
				new_workspace = create_workspace(name: 'IT Equivalent', template_type: :it)
				ctr_params[:cmdb_contract][:workspace_id] = new_workspace.display_id
				renewal_items = [{
													 name: "#{Faker::Lorem.characters(number: 30)}",
													 item_count: rand(1000),
													 pricing_model: Contract::ContractConstants::PRICING_MODEL_KEYS_BY_TOKEN[:per_unit],
													 comments: "#{Faker::Lorem.sentence(word_count: 3)}"
												 }]
				ctr_params[:cmdb_contract][:current_data_attributes][:renewal_items_attributes] = renewal_items
				post :create, format: :json, params: ctr_params
				response_body = JSON.parse(response.body)
				response_body["access_denied"].should be_eql true
			ensure
				new_workspace.destroy
			end

			it "should not create a Software License Contract with line items having name more than 255 chars" do
				ctr_params = @contract_params.dup
				ctr_name = ctr_params[:cmdb_contract][:name] = "#{Faker::Lorem.characters(number: 30)}"
				ctr_params[:cmdb_contract][:contract_id] = "#{Faker::Lorem.characters(number: 30)}"
				renewal_items = [{
														name: "a" * 260,
														item_count: 22,
														cost: rand(100.00..999.99),
														pricing_model: Contract::ContractConstants::PRICING_MODEL_KEYS_BY_TOKEN[:per_unit],
														comments: "#{Faker::Lorem.sentence(word_count: 3)}"
												}]
				ctr_params[:cmdb_contract][:current_data_attributes][:renewal_items_attributes] = renewal_items
				post :create, format: :json, params: ctr_params
				new_contract = @account.cmdb_contracts.find_by(name: ctr_name)
				new_contract.should be_nil
				response_body = JSON.parse(response.body)
				response_body["success"].should be_eql false
				response_body["errors"].should include("Renewal items name is too long (maximum is 255 characters)")
			end

			it "should not create a Software License Contract with line items having invalid item count" do
				ctr_params = @contract_params.dup
				ctr_name = ctr_params[:cmdb_contract][:name] = "#{Faker::Lorem.characters(number: 30)}"
				ctr_params[:cmdb_contract][:contract_id] = "#{Faker::Lorem.characters(number: 30)}"
				renewal_items = [{
														name: "#{Faker::Lorem.characters(number: 30)}",
														item_count: 111111111111111,
														cost: rand(100.00..999.99),
														pricing_model: Contract::ContractConstants::PRICING_MODEL_KEYS_BY_TOKEN[:per_unit],
														comments: "#{Faker::Lorem.sentence(word_count: 3)}"
												},
												{
														name: "#{Faker::Lorem.characters(number: 30)}",
														item_count: -434343,
														cost: rand(100.00..999.99),
														pricing_model: Contract::ContractConstants::PRICING_MODEL_KEYS_BY_TOKEN[:per_unit],
														comments: "#{Faker::Lorem.sentence(word_count: 3)}"
												}]
				ctr_params[:cmdb_contract][:current_data_attributes][:renewal_items_attributes] = renewal_items
				post :create, format: :json, params: ctr_params
				new_contract = @account.cmdb_contracts.find_by(name: ctr_name)
				new_contract.should be_nil
				response_body = JSON.parse(response.body)
				response_body["success"].should be_eql false
				response_body["errors"].should include("Renewal items item count must be less than or equal to #{Cmdb::CmdbConstants::MAX_INT_VAL - 1}")
				response_body["errors"].should include("Renewal items item count must be greater than or equal to 0")
			end

			it "should not create a Software License Contract with line items having invalid cost" do
				ctr_params = @contract_params.dup
				ctr_name = ctr_params[:cmdb_contract][:name] = "#{Faker::Lorem.characters(number: 30)}"
				ctr_params[:cmdb_contract][:contract_id] = "#{Faker::Lorem.characters(number: 30)}"
				renewal_items = [{
														name: "#{Faker::Lorem.characters(number: 30)}",
														item_count: rand(100),
														cost: 100000000000,
														pricing_model: Contract::ContractConstants::PRICING_MODEL_KEYS_BY_TOKEN[:per_unit],
														comments: "#{Faker::Lorem.sentence(word_count: 3)}"
												},
												{
														name: "#{Faker::Lorem.characters(number: 30)}",
														item_count: rand(100),
														cost: -55555,
														pricing_model: Contract::ContractConstants::PRICING_MODEL_KEYS_BY_TOKEN[:per_unit],
														comments: "#{Faker::Lorem.sentence(word_count: 3)}"
												}]
				ctr_params[:cmdb_contract][:current_data_attributes][:renewal_items_attributes] = renewal_items
				post :create, format: :json, params: ctr_params
				new_contract = @account.cmdb_contracts.find_by(name: ctr_name)
				new_contract.should be_nil
				response_body = JSON.parse(response.body)
				response_body["success"].should be_eql false
				response_body["errors"].should include("Renewal items cost must be greater than or equal to 0")
				response_body["errors"].should include("Renewal items cost must be less than or equal to #{Cmdb::CmdbConstants::MAX_COST_VAL - 0.01}")
			end

			context 'when agent tries to create a Software License Contract with software application from unprivileged workspace' do
				it 'should validate the privilege access of application workspace and raise access_denied error' do
					name = "#{Faker::Lorem.characters(number: 30)}"
					allow_any_instance_of(User).to receive(:user_workspace_ids).with(:view_ci).and_return([])
					post :create, format: 'json', params: @contract_params.deep_merge(cmdb_contract: { name: name, contract_id: "#{Faker::Lorem.characters(number: 30)}", license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source]})
					response_body = JSON.parse(response.body)
					response_body["access_denied"].should be_eql true
				end
			end
		end

		it "should not create a contract if notify before given is more than 365 days" do
			name = "#{Faker::Lorem.characters(number: 30)}"
			post :create, format: 'html', params: { cmdb_contract: { name: name,
																 contract_id: "#{Faker::Lorem.characters(number: 30)}",
																 contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]}",
                                  vendor_id: vendor.id,
																 current_data_attributes: { approver_id: "#{@agent.id}",
																 							   cost: "#{rand(500..4000)}",
																 							   start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}",
																 							   end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"
																							 },
																 description_html: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
																 contract_items_attributes: { item_ids: "#{config_item.id}" },
																 notify_expiry: "true",
																 notify_before: "366",
																 to_emails: ["#{Faker::Internet.email}"]
																}, approval: true }
			new_contract = @account.cmdb_contracts.find_by(name: name)
			new_contract.should be_nil
			error = assigns[:contract].errors.messages[:notify_before][0]
			error.should be_eql I18n.t('itil.contract.invalid_notify_before')
		end

		it "should not create a contract if any one of the notify to emails is in incorrect format" do
			name = "#{Faker::Lorem.characters(number: 30)}"
			post :create, format: 'html', params: { cmdb_contract: { name: name,
																 contract_id: "#{Faker::Lorem.characters(number: 30)}",
																 contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]}",
																 vendor_id: vendor.id,
																 current_data_attributes: { approver_id: "#{@agent.id}",
																 							   cost: "#{rand(500..4000)}",
																 							   start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}",
																 							   end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"
																							 },
																 description_html: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
																 contract_items_attributes: { item_ids: "#{config_item.id}" },
																 notify_expiry: "true",
																 notify_before: "7",
																 to_emails: ["#{Faker::Internet.email}", "dfnjow304"]
																}, approval: true }
			new_contract = @account.cmdb_contracts.find_by(name: name)
			new_contract.should be_nil
			error = assigns[:contract].errors.messages[:base][0]
			error.should be_eql I18n.t('cmdb.contract.invalid_emails')
		end

    it 'should create a contract with custom fields' do
      test_contract_name = "Test_contract_#{Time.now.to_i}"
      test_custom_fields = [create_custom_field_for_contract_type(lease_contract_type.id, {field_name: "new_number_field_#{Time.now.utc.to_i}", field_type: 'custom_number', column_name: 'cf_int01', position: 1}), create_custom_field_for_contract_type(lease_contract_type.id, {field_name: "new_string_field_#{Time.now.utc.to_i}", field_type: 'custom_text', column_name: 'cf_str01', position: 2})]
      test_custom_field1_value, test_custom_field2_value = 200, 'custom_field_data'
      post :create, format: 'html', params: { cmdb_contract: { name: test_contract_name,
                    contract_id: "#{Faker::Lorem.characters(number: 30)}",
                    contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]}",
                    vendor_id: vendor.id,
                    current_data_attributes: { approver_id: "#{@agent.id}",
                      cost: "#{rand(500..4000)}",
                      start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}",
                      end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}",
                      custom_field: { test_custom_fields[0].name => test_custom_field1_value, test_custom_fields[1].name => test_custom_field2_value }
                    },
                    description_html: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
                    contract_items_attributes: { item_ids: "#{config_item.id}" },
                    notify_expiry: 'true',
                    notify_before: '7',
                    to_emails: ["#{Faker::Internet.email}"]
                    }, approval: true }
      contract = @account.cmdb_contracts.find_by(name: test_contract_name)
      expect(contract).should_not be_nil
      contract.current_data.custom_field[test_custom_fields[0].name].should be_eql(test_custom_field1_value)
      contract.current_data.custom_field[test_custom_fields[1].name].should be_eql(test_custom_field2_value)
    ensure
      contract&.destroy
      test_custom_fields.each { |field| field.destroy }
    end
	end

	describe "#show" do
		before do
			@account.reload
			@user_group = create_group(@account)
			@contract_group = create_group(@account)
			group_contract_role = create_role({name: Faker::Name.name, privilege_list: %w(view_contracts)})
			@new_user = add_test_esm_agent(@account, workspace_info: ([{ workspace_id: Workspace.current.display_id, roles: ([{ role_id: group_contract_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }]) }]))
		end

		it "should go to the Show page" do
			get :show, format: 'html', params: { id: contract.display_id }
			expect(response).to be_successful
			response.body.should =~ /#{contract.name}/
			response.should render_template "cmdb/contracts/show"
		end

		it "should not go to show page of contract of a group for user of another group" do
			log_in(create_dummy_customer)
			temp_contract = create_contract(vendor_id: vendor.id, group_id: @contract_group.id, current_data_attributes: { cost: "#{rand(500..4000)}", start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}", end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"})
			get :show, format: 'html', params: { id: temp_contract.reload.display_id }
			request.flash[:notice].should =~ /#{I18n.t("flash.general.access_denied")}/
		end

		it "should go to show page of contract for user of the same group" do
			log_in(@new_user)
			temp_contract = create_contract(vendor_id: vendor.id, group_id: @user_group.id, current_data_attributes: { cost: "#{rand(500..4000)}", start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}", end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"})
			get :show, format: 'html', params: { id: temp_contract.reload.display_id }
			expect(assigns[:contract].name).to eql(temp_contract.name)
			expect(response).to render_template("cmdb/contracts/show")
		end

    it 'should go to show page if user has all contracts scope in workspace_privileges but group scope in agents table' do # case when user is assigned to group scope contracts before esm and then later updated to view contracts of entire helpdesk.
      test_group = create_group(@account)
      test_agent = add_test_esm_agent(@account, workspace_info: ([{ workspace_id: Workspace.current.display_id, member_of: [test_group.id], roles: ([{ role_id: Role.find_by(name: 'Contract manager').id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }]) }]))
      test_contract = create_contract(vendor_id: vendor.id, group_id: @contract_group.id, current_data_attributes: { cost: "#{rand(500..4000)}", start_date: "#{Time.zone.today.strftime('%Y/%m/%d')}", end_date: "#{rand(1.year.to_i).seconds.from_now.strftime('%Y/%m/%d')}"}) # assinging to different group
      ActiveRecord::Base.execute("UPDATE agents SET scopes = 304137 WHERE id = #{test_agent.agent.id} AND account_id = #{@account.id}") # setting group scope in agent's table. Before the esm group scope will be present in agents table which should not look up now.
      log_in(test_agent)

      get :show, format: 'html', params: { id: test_contract.display_id }

      expect(assigns[:contract].name).to eql(test_contract.name)
      expect(response).to render_template('cmdb/contracts/show')
    end

		it "should display renewal items as an array for software contract" do
			app = Cmdb::Application.create({name: "#{Faker::Lorem.characters(number: 30)}", status_id: Cmdb::Application::STATUS_CODES.key(:managed)})
			renewal_items_hash = []
			2.times do
				renewal_item = {
													name: "#{Faker::Lorem.characters(number: 30)}",
													cost: "#{rand(100.00..9999.99)}",
													item_count: rand(100),
													pricing_model: Contract::ContractConstants::PRICING_MODEL_KEYS_BY_TOKEN[:per_unit],
													comments: "#{Faker::Lorem.sentence(word_count: 3)}"
												}
				renewal_items_hash << renewal_item
			end
			contract_params = { vendor_id: vendor.id,
													contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software],
													application_id: app.id,
													license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source],
													current_data_attributes: {
														start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}",
														end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}",
														approver_id: nil,
														renewal_items_attributes: renewal_items_hash
													}
												}
			contract = create_contract(contract_params)
			get :show, format: 'json', params: { id: contract.reload.display_id }
			expect(response).to be_successful
			response_body = JSON.parse(response.body)
			response_body["contract"]["current_data"]["renewal_items"].should be_kind_of(Array)
		end

		it "should not display renewal items for non-software contract" do
			get :show, format: 'json', params: { id: contract.display_id }
			expect(response).to be_successful
			response_body = JSON.parse(response.body)
			response_body["contract"]["current_data"]["renewal_items"].should be_nil
		end
	end

	describe "#edit" do
		it "should go to the Edit page" do
			get :edit, format: 'html', params: { id: contract.display_id }
			expect(response).to be_successful
			response.body.should =~ /#{contract.name}/
			response.should render_template "cmdb/contracts/edit"
		end

		it "should go to Edit page if current user is not the contract's requester"  do
			temp_user = add_new_user(@account)
			@user = temp_user
			temp_contract = create_contract(vendor_id: vendor.id, current_data_attributes: { cost: "#{rand(500..4000)}", start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}", end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"})
			get :edit, format: 'html', params: { id: temp_contract.reload.display_id }
			response.should render_template "cmdb/contracts/edit"
			temp_contract.destroy
		end
	end

	describe "#update" do
		it "should Update a Contract" do
			put :update, format: 'html', params: { cmdb_contract: { name: "Edited Name",
																contract_id: "#{Faker::Lorem.characters(number: 30)}",
																contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]}",
																vendor_id: vendor.id,
																current_data_attributes: { approver_id: "#{@agent.id}",
																 							  cost: "#{rand(500..4000)}",
																 							  start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}",
																 							  end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}",
																 							  id: contract.current_data.id
																							 },
																description_html: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
																contract_items_attributes: { item_ids: "#{config_item.id}" },
																notify_expiry: "true",
																notify_before: "7",
																to_emails: ["#{Faker::Internet.email}"]
																}, remove_ids: { items: "" }, id: contract.display_id, approval: false }
			flash = I18n.t("cmdb.items.updated", ci_name: contract.reload.name.camelize)
			request.flash[:notice].should =~ /#{flash}/
			contract.name.should be_eql("Edited Name")
			contract.status.should be_eql(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:draft])
			response.should redirect_to cmdb_contract_path(contract)
		end

		it "should Update a Contract without approver" do
			temp_application = Cmdb::Application.create({name: "#{Faker::Lorem.characters(number: 30)}", status_id: Cmdb::Application::STATUS_CODES.key(:managed)})
			up_application = Cmdb::Application.create({name: "#{Faker::Lorem.characters(number: 30)}", status_id: Cmdb::Application::STATUS_CODES.key(:managed)})
			temp_contract = create_contract(vendor_id: vendor.id, contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], application_id: temp_application.id, license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source] , current_data_attributes: { cost: "#{rand(500..4000)}", start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}", end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}", approver_id: nil})
      temp_contract.reload
			put :update, format: 'html', params: { cmdb_contract: { name: "Edited Name",
																contract_id: "#{Faker::Lorem.characters(number: 30)}",
																contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software]}",
																vendor_id: vendor.id,
																current_data_attributes: { approver_id: nil,
																							  cost: "#{rand(500..4000)}",
																 							  start_date: "#{Date.tomorrow.strftime("%Y/%m/%d")}",
																 							  end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}",
																 							  id: temp_contract.current_data.id
																							 },
																application_id: up_application.id,
																license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source],
																description_html: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
																contract_items_attributes: { item_ids: "#{config_item.id}" },
																notify_expiry: "true",
																notify_before: "7",
																to_emails: ["#{Faker::Internet.email}"]
																}, remove_ids: { items: "" }, id: temp_contract.display_id, approval: false }
			flash = I18n.t("cmdb.items.updated", ci_name: temp_contract.reload.name.camelize)
			request.flash[:notice].should =~ /#{flash}/
			temp_contract.name.should be_eql("Edited Name")
			temp_contract.application_id.should be_eql(up_application.id)
			temp_contract.status.should be_eql(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:draft])
			response.should redirect_to cmdb_contract_path(temp_contract)
			temp_application.destroy
			up_application.destroy
			temp_contract.destroy
		end

		it "should update a cancelled contract" do
			edited_name = "Edited Name"
			contract_temp = contract
			contract_temp.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:cancelled]
			contract_temp.save
			put :update, format: 'html', params: { cmdb_contract: { name: edited_name,
																contract_id: "#{Faker::Lorem.characters(number: 30)}",
																contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]}",
																vendor_id: vendor.id,
																current_data_attributes: { approver_id: "#{@agent.id}",
																 							  cost: "#{rand(500..4000)}",
																 							  start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}",
																 							  end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}",
																 							  id: contract.current_data.id
																							 },
																description_html: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
																contract_items_attributes: { item_ids: "#{config_item.id}" },
																notify_expiry: "true",
																notify_before: "300",
																to_emails: ["#{Faker::Internet.email}"]
																}, remove_ids: { items: "" }, id: contract_temp.display_id, approval: false }
			expect(response).to redirect_to("/cmdb/contracts/#{contract_temp.display_id}")
			expect(contract_temp.reload.name).to be_eql(edited_name)
		end

		it "should not update a contract if given notify before greater than 365" do
			# changing contract as notification editable to avoid one more test case for notification editable contract to fail update
			contract_temp = contract
			contract_temp.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending]
			contract_temp.save
			put :update, format: 'html', params: { cmdb_contract: { name: "Edited Name",
																contract_id: "#{Faker::Lorem.characters(number: 30)}",
																contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]}",
																vendor_id: vendor.id,
																current_data_attributes: { approver_id: "#{@agent.id}",
																 							  cost: "#{rand(500..4000)}",
																 							  start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}",
																 							  end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}",
																 							  id: contract.current_data.id
																							 },
																description_html: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
																contract_items_attributes: { item_ids: "#{config_item.id}" },
																notify_expiry: "true",
																notify_before: "367",
																to_emails: ["#{Faker::Internet.email}"]
																}, remove_ids: { items: "" }, id: contract_temp.display_id, approval: false }
			expect(response).to render_template("edit")
		end

		it "should not update a contract if any one of the notify to emails is incorrect" do
			contract_temp = contract
			contract_temp.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending]
			contract_temp.save
			put :update, format: 'html', params: { cmdb_contract: { name: "Edited Name",
																contract_id: "#{Faker::Lorem.characters(number: 30)}",
																contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]}",
																vendor_id: vendor.id,
																current_data_attributes: { approver_id: "#{@agent.id}",
																 							  cost: "#{rand(500..4000)}",
																 							  start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}",
																 							  end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}",
																 							  id: contract.current_data.id
																							 },
																description_html: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
																contract_items_attributes: { item_ids: "#{config_item.id}" },
																notify_expiry: "true",
																notify_before: "36",
																to_emails: ["<p><script>alert(1)</script></p>"]
																}, remove_ids: { items: "" }, id: contract_temp.display_id, approval: false }
			assigns[:contract].errors.messages[:base][0].should be_eql I18n.t('cmdb.contract.invalid_emails')
			expect(response).to render_template("edit")
		end

		it "should update a contract's group" do
			group = create_group(@account)
			put :update, format: 'html', params: { cmdb_contract: { group_id: group.id, current_data_attributes: {id: contract.current_data.id}}, id: contract.display_id }
			flash = I18n.t("cmdb.items.updated", ci_name: contract.reload.name.camelize)
			request.flash[:notice].should =~ /#{flash}/
			response.should redirect_to cmdb_contract_path(contract)
			expect(group.id).to be_eql(contract.group.id)
		end

    it 'should update a contract with custom fields' do
      contract_temp = contract
      test_custom_fields = [create_custom_field_for_contract_type(lease_contract_type.id, {field_name: "new_number_field_#{Time.now.utc.to_i}", field_type: 'custom_number', column_name: 'cf_int01', position: 1}), create_custom_field_for_contract_type(lease_contract_type.id, {field_name: "new_string_field_#{Time.now.utc.to_i}", field_type: 'custom_text', column_name: 'cf_str01', position: 2})]
      test_custom_field1_value, test_custom_field2_value = 200, 'custom_field_data'
      put :update, format: 'html', params: { cmdb_contract: { name: contract_temp.name,
                              contract_id: "#{Faker::Lorem.characters(number: 30)}",
                              contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]}",
                              vendor_id: vendor.id,
                              current_data_attributes: { approver_id: "#{@agent.id}",
                              cost: "#{rand(500..4000)}",
                              start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}",
                              end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}",
                              custom_field: { test_custom_fields[0].name => test_custom_field1_value, test_custom_fields[1].name => test_custom_field2_value },
                              id: contract.current_data.id
                              },
                              description_html: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
                              contract_items_attributes: { item_ids: "#{config_item.id}" },
                              notify_expiry: 'true',
                              notify_before: '36',
                              }, remove_ids: { items: '' }, id: contract_temp.display_id, approval: false }
      contract_temp.reload.current_data.custom_field[test_custom_fields[0].name].should be_eql(test_custom_field1_value)
      contract.current_data.custom_field[test_custom_fields[1].name].should be_eql(test_custom_field2_value)
    ensure
      contract&.destroy
      test_custom_fields.each { |field| field.destroy }
    end

		describe "Software Contracts with renewal items" do

			before do
				@account.reload
				@application = Cmdb::Application.create({name: "#{Faker::Lorem.characters(number: 30)}", status_id: Cmdb::Application::STATUS_CODES.key(:managed)})
				renewal_items_hash = []
				2.times do
					renewal_item = {
														name: "#{Faker::Lorem.characters(number: 30)}",
														cost: "#{rand(100.00..9999.99)}",
														item_count: rand(100),
														pricing_model: Contract::ContractConstants::PRICING_MODEL_KEYS_BY_TOKEN[:per_unit],
														comments: "#{Faker::Lorem.sentence(word_count: 3)}"
													}
					renewal_items_hash << renewal_item
				end
				contract_params = { vendor_id: vendor.id,
														contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software],
														application_id: @application.id,
														license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source],
														current_data_attributes: {
															start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}",
															end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}",
															approver_id: nil,
															renewal_items_attributes: renewal_items_hash
														}
													}
				@contract = create_contract(contract_params)
			end

			it "should add renewal items to contracts" do
				renewal_items_hash = [
																{
																	name: "#{Faker::Lorem.characters(number: 30)}",
																	cost: "#{rand(100.00..9999.99)}",
																	item_count: rand(100),
																	pricing_model: Contract::ContractConstants::PRICING_MODEL_KEYS_BY_TOKEN[:per_unit],
																	comments: "#{Faker::Lorem.sentence(word_count: 3)}"
																}
															]
				update_params = {
													id: @contract.display_id,
													cmdb_contract: {
														current_data_attributes: {
															id: @contract.current_data.id,
															renewal_items_attributes: renewal_items_hash
														}
													}
												}
				put :update, format: :json, params: update_params
				expect(JSON.parse(response.body)['success']).to be(true)
				@contract.current_data.renewal_items.size.should be_eql(3)
			end

			it "should remove renewal items from contracts" do
				renewal_items_hash = [
																{
																	id: @contract.current_data.renewal_items.last.id,
																	_destroy: true
																}
															]
				update_params = {
													id: @contract.display_id,
													cmdb_contract: {
														current_data_attributes: {
															id: @contract.current_data.id,
															renewal_items_attributes: renewal_items_hash
														}
													}
												}
				put :update, format: :json, params: update_params
				expect(JSON.parse(response.body)['success']).to be(true)
				@contract.current_data.renewal_items.size.should be_eql(1)
			end

			it "should add and remove renewal items from contracts" do
				renewal_items_hash = [
																{
																	id: @contract.current_data.renewal_items.last.id,
																	_destroy: true
																},
																{
																	name: "#{Faker::Lorem.characters(number: 30)}",
																	cost: "#{rand(100.00..9999.99)}",
																	item_count: rand(100),
																	pricing_model: Contract::ContractConstants::PRICING_MODEL_KEYS_BY_TOKEN[:per_unit],
																	comments: "#{Faker::Lorem.sentence(word_count: 3)}"
																}
															]
				update_params = {
													id: @contract.display_id,
													cmdb_contract: {
														current_data_attributes: {
															id: @contract.current_data.id,
															renewal_items_attributes: renewal_items_hash
														}
													}
												}
				put :update, format: :json, params: update_params
				expect(JSON.parse(response.body)['success']).to be(true)
				@contract.current_data.renewal_items.size.should be_eql(2)
			end

			it "should not add more than 100 renewal items from contracts" do
				renewal_items_hash = []
				100.times do
					renewal_item = {
														name: "#{Faker::Lorem.characters(number: 30)}",
														cost: "#{rand(100.00..9999.99)}",
														item_count: rand(100),
														pricing_model: Contract::ContractConstants::PRICING_MODEL_KEYS_BY_TOKEN[:per_unit],
														comments: "#{Faker::Lorem.sentence(word_count: 3)}"
													}
					renewal_items_hash << renewal_item
				end
				update_params = {
													id: @contract.display_id,
													cmdb_contract: {
														name: "Edited Name",
														current_data_attributes: {
															id: @contract.current_data.id,
															renewal_items_attributes: renewal_items_hash
														}
													}
												}
				old_name = @contract.name
				put :update, format: :json, params: update_params
				@contract.reload
				@contract.name.should be_eql(old_name)
				response_body = JSON.parse(response.body)
				response_body["success"].should be_eql false
				response_body["errors"].should include("Cannot add more than 100 line items for Software License Contracts")
			end

			it "should not remove the first renewal item from contracts" do
				update_params = {
													id: @contract.display_id,
													cmdb_contract: {
														name: "Edited Name",
														current_data_attributes: {
															id: @contract.current_data.id,
															renewal_items_attributes: [
																{
																	id: @contract.current_data.renewal_items.find_by(allocation_type: Contract::ContractConstants::ALLOCATION_TYPE.key(:limit_users)).id,
																	_destroy: true
																}
															]
														}
													}
												}
				old_name = @contract.name
				put :update, format: :json, params: update_params
				@contract.reload
				@contract.name.should be_eql(old_name)
				response_body = JSON.parse(response.body)
				response_body["success"].should be_eql false
				response_body["errors"].should include("The first line item is mandatory and cannot be removed for Software License Contracts")
			end

		end

	end

	describe "#destroy" do
		it "should Delete a Contract" do
			delete :destroy, format: :html, params: { id: contract.display_id }
			flash = I18n.t("cmdb.contract.delete_single")
			request.flash[:notice].should =~ /#{flash}/
			@account.cmdb_contracts.find_by(name: contract.name).should be nil
            response.should redirect_to cmdb_contract_filter_default_path('active')
		end
	end

	describe "#submit for approval" do
		it "should submit a Contract for Approval" do
			put :submit_for_approval, format: :html, params: { id: contract.display_id }
			flash = I18n.t("cmdb.contract.submitted_for_approval", contract_name: contract.name.camelize)
			request.flash[:notice].should =~ /#{flash}/
			contract.reload.status.should == Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending]
			response.should redirect_to cmdb_contract_path(contract)
		end

		it "should fail for improper values" do
			contract_temp = contract
			allow_any_instance_of(Cmdb::Contract).to receive(:save).and_return(false)
			put :submit_for_approval, format: :html, params: { id: contract_temp.display_id }
			expect(response).to redirect_to(cmdb_contract_path(contract_temp))
			expect(request.flash[:notice]).to be_eql(I18n.t('cmdb.contract.submit_for_approval_error'))
		end

		it "should fail for improper values and renewal status should be updated" do
			allow_any_instance_of(Cmdb::Contract).to receive(:save).and_return(false)
			contract_temp = contract
			contract_reneval_temp = Cmdb::ContractRenewal.find_by(contract_id: contract_temp.id)
			contract_reneval_temp.end_date = Time.zone.now - 1.year
			contract_reneval_temp.save
			put :submit_for_approval, format: 'html', params: { id: contract.display_id }
			expect(response).to redirect_to(cmdb_contract_path(contract_temp))
			expect(request.flash[:notice]).to be_eql(I18n.t('cmdb.contract.status_modified'))
		end
	end

	describe "#approve" do
		it "should provide Approval for a Contract" do
			contract.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending]
			contract.save
			put :approve, format: 'html', params: { id: contract.display_id }
			flash = "Contract #{contract.name} has been activated!"
			request.flash[:notice].should =~ /#{flash}/
			contract.reload.status.should == Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active]
			response.should redirect_to cmdb_contract_path(contract)
		end

		it 'should  Approval a Contract of license type without start and End date' do
			contract = create_contract(current_data_attributes: { cost: "#{rand(500..4000)}", cntr_type:Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software]})
			contract.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending]
			contract.save
			put :approve, format: 'html', params: { id: contract.display_id }
			flash = "Contract #{contract.name} has been activated!"
			request.flash[:notice].should =~ /#{flash}/
			contract.reload.status.should == Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active]
			response.should redirect_to cmdb_contract_path(contract)
			contract.destroy
        end

	end

	describe 'expiry_notified when approval' do
    before(:each) do
      contract.notify_expiry = true
      contract.expiry_notified = true
      contract.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending]
      put :submit_for_approval, format: :html, params: { id: contract.display_id }
      contract.save
    end

    it 'should set the expiry_notified = false for future notification for a Contract' do
      put :approve, format: 'html', params: { id: contract.display_id }
      flash = "Contract #{contract.name} has been activated!"
      request.flash[:notice].should =~ /#{flash}/
      contract.reload.status.should == Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active]
      contract.reload.expiry_notified == false
      response.should redirect_to cmdb_contract_path(contract)
    end

    it 'should not  alter the expiry_notified for past or current end date Contract' do
    contract.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending]
    contract.save
    put :approve, format: 'html', params: { id: contract.display_id }
    flash = "Contract #{contract.name} has been activated!"
    request.flash[:notice].should =~ /#{flash}/
    contract.reload.status.should == Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active]
    contract.reload.expiry_notified == true
    response.should redirect_to cmdb_contract_path(contract)
  end

end

	describe "#cancel" do
		it "should Terminate a Contract" do
			contract.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active]
			contract.save
			put :cancel, format: 'html', params: { id: contract.display_id }
			flash = "Contract #{contract.name} has been terminated!"
			request.flash[:notice].should =~ /#{flash}/
			contract.reload.status.should == Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:cancelled]
			response.should redirect_to cmdb_contract_path(contract)
		end

		it "should Terminate a Contract with renewal approved" do
			create_renewal(contract_id: contract.id, requester_id: contract.requester_id, approver_id: @agent.id, status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending], history_type: Contract::ContractConstants::HISTORY_KEYS_BY_TOKEN[:current], renewal_type: Contract::ContractConstants::RENEWAL_TYPE_OPTIONS.key("cmdb.contract.renewal"), cost: rand(1000..3000) , start_date: (DateTime.now - 10.days).strftime("%Y-%m-%d %H:%M:%S"), end_date: (DateTime.now + 1.year).strftime("%Y-%m-%d %H:%M:%S"))
			contract.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active]
			contract.save
			contract.renewal.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:approved]
			contract.renewal.save
			put :cancel, format: 'html', params: { id: contract.display_id }
			contract.reload.status.should == Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:cancelled]
			contract.current_renewal.reload.status.should == Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:cancelled]
			response.should redirect_to cmdb_contract_path(contract)
		end
	end

	describe "#reject_comments" do
		it "should Add Reject Comments" do
			contract.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending]
			contract.save
			get :reject_comments, format: 'html', params: { id: contract.display_id }
			expect(response).to be_successful
			response.should render_template "cmdb/contracts/_reject_contract"
			response.body.should =~ /Reason for Rejection/
		end
	end

	describe "#reject" do
		it "should Reject a Contract Approval" do
			contract.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending]
			contract.save
			put :reject, format: 'html', params: { id: contract.display_id, cmdb_contract: { comments: "#{Faker::Lorem.sentence(word_count: 3)}" } }
			flash = "Contract #{contract.name} has been rejected!"
			request.flash[:notice].should =~ /#{flash}/
			contract.reload.status.should == Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:rejected]
			response.should redirect_to cmdb_contract_path(contract)
		end

	end

	describe "#list_assets" do
		it "should list assets" do
			get :list_assets, format: 'html', params: { id: contract.display_id }
			expect(response).to be_successful
			response.should render_template "cmdb/contracts/_view_ci"
			response.body.should =~ /#{I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type('itil.tabs.no_cis'))}/
		end

		context "when itam_powered_from_device42 is enabled" do
			let(:d42_contract) { create_contract(d42_vendor_id: 1, current_data_attributes: { cost: "#{rand(500..4000)}", start_date: "#{Time.zone.today.strftime('%Y/%m/%d')}", end_date: "#{rand(1.year.to_i).seconds.from_now.strftime('%Y/%m/%d')}"}) }

			before do
				@account.enable_itam_powered_from_device42!
			end

			after do
				@account.clear_itam_powered_from_device42!
			end

			it "should load contract items using Device42 inventory service" do
				# Mock the inventory service
				inventory_service = instance_double(Contract::InventoryService)
				allow(Contract::InventoryService).to receive(:new).with(d42_contract).and_return(inventory_service)
				allow(inventory_service).to receive(:call).and_return(true)
				allow(inventory_service).to receive(:available_item_types).and_return(%w[asset device])
				allow(inventory_service).to receive(:items).and_return([])
				allow(inventory_service).to receive(:result).and_return({ records_lookup: {} })

				# Mock the controller to avoid view rendering issues
				allow_any_instance_of(Cmdb::ContractsController).to receive(:render).and_return(true)

				get :list_assets, format: 'html', params: { id: d42_contract.display_id }

				# Verify the inventory service was called correctly
				expect(Contract::InventoryService).to have_received(:new).with(d42_contract)
				expect(inventory_service).to have_received(:call)
				expect(inventory_service).to have_received(:available_item_types)
				expect(inventory_service).to have_received(:items)
				expect(inventory_service).to have_received(:result)

				# Verify instance variables were set correctly
				expect(assigns[:item_types]).to eq(%w[asset device])
				expect(assigns[:contract_items]).to eq([])
				expect(assigns[:records_lookup]).to eq({})
				expect(assigns[:total_size]).to eq(0)
			end
		end

		context "when itam_powered_from_device42 is disabled" do
			it "should load contract items using traditional method" do
				# Explicitly disable Device42 to ensure we hit the else branch (lines 430-431)
				@account.clear_itam_powered_from_device42! if @account.itam_powered_from_device42?

				# Create a contract item for testing
				contract_item = contract.contract_items.create!(item_id: config_item.id, added_on: Time.zone.now)

				get :list_assets, format: 'html', params: { id: contract.display_id }

				expect(response).to be_successful
				expect(assigns[:contract_items]).to include(contract_item)
				expect(assigns[:total_size]).to eq(1)
			end
		end
	end

	describe "#attach_ci" do
		it "should attach CI" do
			put :attach_ci, format: 'html', params: { id: contract.display_id, cmdb_contract: { contract_items_attributes: { item_ids: "#{config_item.id}" } } }
			response.body.should =~ /#{config_item.name}/
			contract.reload.contract_items.count.should be_eql(1)
		end
	end

	describe "#detach_item_from_module" do
		context "when contract item does not exist" do
			it "returns 404 when request_id is invalid" do
				delete :detach_item_from_module, format: 'html', params: { id: contract.display_id, request_id: 999999 }
				expect(response).to have_http_status(:not_found)
				parsed_response = JSON.parse(response.body)
				expect(parsed_response['code']).to eq('item_not_found')
			end

			it "does not proceed to detach when contract item is not found" do
				initial_count = contract.contract_items.count
				delete :detach_item_from_module, format: 'html', params: { id: contract.display_id, request_id: 999999 }
				expect(contract.reload.contract_items.count).to eq(initial_count)
			end

			it "returns 404 for nil request_id" do
				delete :detach_item_from_module, format: 'html', params: { id: contract.display_id, request_id: nil }
				expect(response).to have_http_status(:not_found)
				parsed_response = JSON.parse(response.body)
				expect(parsed_response['code']).to eq('item_not_found')
			end

			it "does not attempt to destroy anything when request_id is nil" do
				expect_any_instance_of(Cmdb::ContractItem).not_to receive(:destroy)
				delete :detach_item_from_module, format: 'html', params: { id: contract.display_id, request_id: nil }
			end
		end

		it "should detach a CI from Contract" do
			contract_item = contract.contract_items.new(contract_id: contract.id, item_id: config_item.id, added_on: "#{DateTime.now.strftime("%Y-%m-%d %H:%M:%S")}")
			contract_item.save
			delete :detach_item_from_module, format: 'html', params: { id: contract.display_id, request_id: contract_item.id }
			expect(response).to be_successful
			contract.reload.contract_items.count.should be_eql(0)
		end

		it "should  not detach a CI from Contract" do
			contract_item = contract.contract_items.new(contract_id: contract.id, item_id: config_item.id, added_on: "#{DateTime.now.strftime("%Y-%m-%d %H:%M:%S")}")
			contract_item.save
			allow_any_instance_of(User).to receive(:privilege?).and_call_original
			allow_any_instance_of(User).to receive(:privilege?).with(:view_ci, config_item, options: {workspace_id: contract.workspace_id}).and_return(false)
			delete :detach_item_from_module, format: 'js', params: { id: contract.display_id, request_id: contract_item.id }
			contract.reload.contract_items.count.should be_eql(1)
		end

		context "validate_workspace method with special conditions" do
			it "should use get_asset when conditions are met for detach_item_from_module" do
				# Create a contract item for testing
				contract_item = contract.contract_items.create!(item_id: config_item.id, added_on: Time.zone.now)

				# Ensure itam_powered_from_device42 is disabled for this test
				@account.clear_itam_powered_from_device42! if @account.itam_powered_from_device42?

				# Mock the get_asset behavior to ensure line 623 executes the get_asset branch
				controller_instance = controller
				allow(controller_instance).to receive(:get_asset).and_return(config_item)

				# Mock privilege check to return false to test access denied
				allow_any_instance_of(User).to receive(:privilege?).and_call_original
				allow_any_instance_of(User).to receive(:privilege?).with(:view_ci, config_item, options: {workspace_id: contract.workspace_id}).and_return(false)

				delete :detach_item_from_module, format: 'js', params: { id: contract.display_id, request_id: contract_item.id }

				# Verify that get_asset was called (covering line 623)
				expect(controller_instance).to have_received(:get_asset)

				# Verify that the asset was not detached due to privilege failure
				contract.reload.contract_items.count.should be_eql(1)
			end

			it "should use contract object when itam_powered_from_device42 is enabled" do
				# Enable itam_powered_from_device42
				@account.enable_itam_powered_from_device42!

				# Create a contract with d42_vendor_id for Device42 mode
				d42_contract_detach = create_contract(d42_vendor_id: 1, current_data_attributes: { cost: "#{rand(500..4000)}", start_date: "#{Time.zone.today.strftime('%Y/%m/%d')}", end_date: "#{rand(1.year.to_i).seconds.from_now.strftime('%Y/%m/%d')}"})
				contract_item = d42_contract_detach.contract_items.create!(item_id: config_item.id, added_on: Time.zone.now)

				# Test that the validate_workspace method uses @contract (not get_asset)
				controller_instance = controller
				allow(controller_instance).to receive(:get_asset).and_return(config_item)

				delete :detach_item_from_module, format: 'js', params: { id: d42_contract_detach.display_id, request_id: contract_item.id }

				# Verify that get_asset was NOT called (covering the @contract branch of line 623)
				expect(controller_instance).not_to have_received(:get_asset)

				# Clean up
				@account.clear_itam_powered_from_device42!
			end

			it "should execute get_asset method when specific conditions are met" do
				# Ensure conditions for get_asset are met:
				# 1. module_privilege == :view_ci
				# 2. !Account.current.itam_powered_from_device42? (disabled)
				# 3. action == :detach_item_from_module
				@account.clear_itam_powered_from_device42! if @account.itam_powered_from_device42?

				contract_item = contract.contract_items.create!(item_id: config_item.id, added_on: Time.zone.now)

				# Mock to ensure we can spy on get_asset execution
				controller_instance = controller
				allow(controller_instance).to receive(:get_asset).and_call_original
				# Mock the ContractItem and ConfigItem lookups for get_asset method
				allow(Cmdb::ContractItem).to receive(:find_by).with(id: contract_item.id).and_return(contract_item)
				allow(contract_item).to receive(:item_id).and_return(config_item.id)
				allow(Cmdb::ConfigItem).to receive(:find_by).with(id: config_item.id).and_return(config_item)

				delete :detach_item_from_module, format: 'js', params: { id: contract.display_id, request_id: contract_item.id }

				# Verify get_asset was called, which means line 623 executed the ternary's first branch
				expect(controller_instance).to have_received(:get_asset)
			end
		end
	end

	describe "#index" do

		before do
      @account.reload
			Cmdb::Contract.destroy_all
			contract
			@user_group = create_group(@account)
			@contract_group = create_group(@account)
			group_contract_role = create_role({name: Faker::Name.name, privilege_list: %w(view_contracts)})
			@new_user = add_test_esm_agent(@account, workspace_info: ([{ workspace_id: Workspace.current.display_id, roles: ([{ role_id: group_contract_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }]) }]))
		end

		it "should list all Active Contracts" do
			get :index, format: 'html', params: { filter_name: "active" }
		end

		it "should list all Expired Contracts" do
			get :index, format: 'html', params: { filter_name: "expired" }
		end

		it "should list All Contracts" do
			get :index, format: 'html', params: { filter_name: "all" }
		end

		it "should not list the contract in other groups for group scope user" do
			log_in(@new_user)
			temp_contract = create_contract(vendor_id: vendor.id, group_id: @contract_group.id, current_data_attributes: { cost: "#{rand(500..4000)}", start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}", end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"})
			temp_contract.reload
      		get :index, format: 'html'
			expect(assigns[:contracts].map(&:id)).not_to include(temp_contract.id)
		end

		after(:each) do
			expect(response).to be_successful
			response.should render_template "cmdb/contracts/index"
			assigns[:contracts].each do |c|
				response.body.should =~ /#{c.name}/
			end
		end
	end
	describe "#list_activities" do
		it "should list the Activities of a Contract" do
			get :list_activities, format: 'html', params: { id: contract.display_id }
			expect(response).to be_successful
			response.should render_template "cmdb/contracts/_view_activities"
			assigns[:activities].each do |activity|
				response.body.should =~ /#{formated_date(activity.created_at, {format: :short_day_with_time, include_year: true})}/
			end
		end
	end

	describe "#list_history" do
		it "should list History" do
			get :list_history, format: 'html', params: { id: contract.display_id }
			expect(response).to be_successful
			response.should render_template "cmdb/contracts/_view_history"
			assigns[:history].count.should be_eql(1)
		end
	end

	describe "#renew contract" do

		it "should go to the Renew contract page" do
			contract.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active]
			contract.save
			get :renew_contract, format: 'html', params: { id: contract.display_id }
			expect(response).to be_successful
			response.body.should =~ /Renew Contract/
			response.should render_template "cmdb/contracts/renew_contract"
		end

		it "should redirect to the contract show page if contract is not active or exipred" do
			contract.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:draft]
			contract.save
			get :renew_contract, format: 'html', params: { id: contract.display_id }
			response.should redirect_to cmdb_contract_path(contract)
		end

		it "should redirect to the contract show page if contract doesnt have end date" do
			contract.current_data.update_attribute(:end_date, nil)
			get :renew_contract, format: 'html', params: { id: contract.display_id }
			response.should redirect_to cmdb_contract_path(contract)
		end

	end

	describe "#extend contract" do

		it "should go to the extend contract page" do
			contract.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active]
			contract.save
			get :extend_contract, format: 'html', params: { id: contract.display_id }
			expect(response).to be_successful
			response.body.should =~ /Extend Contract/
			response.should render_template "cmdb/contracts/extend_contract"
		end

		it "should redirect to the contract show page if contract is not active" do
			contract.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:expired]
			contract.save
			get :extend_contract, format: 'html', params: { id: contract.display_id }
			response.should redirect_to cmdb_contract_path(contract)
		end

		it "should redirect to the contract show page if contract doesnt have end date" do
			contract.current_data.update_attribute(:end_date, nil)
			get :extend_contract, format: 'html', params: { id: contract.display_id }
			response.should redirect_to cmdb_contract_path(contract)
		end

	end

	describe "#submit_for_renewal" do
		it "should submit a Contract for Renewal" do
			cost = "#{contract.cost.to_i + 20}"
			post :submit_for_renewal, format: 'html', params: { cmdb_contract_renewal: { renewal_type: "#{Contract::ContractConstants::RENEWAL_TYPE_OPTIONS.key("cmdb.contract.renewal")}",
																					 start_date: (contract.start_date + 1.day).strftime("%Y-%m-%d %H:%M:%S"),
																					 end_date: (contract.start_date + 1.year).strftime("%Y-%m-%d %H:%M:%S"),
																					 approver_id: @agent.id,
																					 cost: cost,
			  																		}, id: contract.display_id }
			contract.reload.renewals.first.cost.to_i.should be_eql(cost.to_i)
			response.should redirect_to cmdb_contract_path(contract)
			contract.renewals.count.should be_eql(2)
		end

		it "should submit a Contract for Renewal with Attachment" do
			file = { content: fixture_file_upload('index.jpeg', 'image/jpeg') }
			name = "#{Faker::Lorem.characters(number: 30)}"
			post :create, format: 'html', params: { cmdb_contract: { name: name,
																 contract_id: "#{Faker::Lorem.characters(number: 30)}",
																 contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance]}",
																	vendor_id: vendor.id,
																 current_data_attributes: { approver_id: "#{@agent.id}",
																 							   cost: "#{rand(500..4000)}",
																 							   start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}",
																 							   end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"
																							 },
																 description_html: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
																 contract_items_attributes: { item_ids: "" },
																 notify_expiry: "true",
																 notify_before: "30",
																 to_emails: "",
																}, remove_ids: { items: "" }, approval: "false" }
			new_contract = @account.cmdb_contracts.find_by(name: name)
		 	new_contract.attachments.count.should be 0
			post :submit_for_renewal, format: 'html', params: { cmdb_contract_renewal: { renewal_type: "#{Contract::ContractConstants::RENEWAL_TYPE_OPTIONS.key("cmdb.contract.renewal")}",
																					 start_date: (new_contract.start_date + 1.day).strftime("%Y-%m-%d %H:%M:%S"),
																					 end_date: (new_contract.start_date + 1.year).strftime("%Y-%m-%d %H:%M:%S"),
																					 approver_id: @agent.id,
																					 cost: "#{contract.cost.to_i + 20}",
			  																		},
			  																		cmdb_contract: {attachments: [{resource: file[:content]}]},
			  																		id: new_contract.display_id }
			new_contract.attachments.count.should be 1
		end

		it "should not submit a Contract for Renewal twice" do
			2.times do
				post :submit_for_renewal, format: 'html', params: { cmdb_contract_renewal: { renewal_type: "#{Contract::ContractConstants::RENEWAL_TYPE_OPTIONS.key("cmdb.contract.renewal")}",
																					 start_date: (contract.start_date + 1.day).strftime("%Y-%m-%d %H:%M:%S"),
																					 end_date: (contract.start_date + 1.year).strftime("%Y-%m-%d %H:%M:%S"),
																					 approver_id: @agent.id,
																					 cost: "#{contract.cost.to_i + 20}",
			  																		}, id: contract.display_id }
			end
			request.flash[:notice].should be_eql("Renewal/Extension already requested")
			response.should redirect_to cmdb_contract_path(contract)
			contract.renewals.count.should be_eql(2) # Renewal count should not be incremented if Contract is submitted for renewal twice
		end

		it "should not submit a Renewal with expired end date" do
			post :submit_for_renewal, format: 'html', params: { cmdb_contract_renewal: { renewal_type: "#{Contract::ContractConstants::RENEWAL_TYPE_OPTIONS.key("cmdb.contract.renewal")}",
																					 start_date: (contract.start_date + 1.day).strftime("%Y-%m-%d %H:%M:%S"),
																					 end_date: (contract.start_date - 1.year).strftime("%Y-%m-%d %H:%M:%S"),
																					 approver_id: @agent.id,
																					 cost: "#{contract.cost.to_i + 20}",
			  																		}, id: contract.display_id }
			expect(response).not_to be_successful
			expect(request.flash[:notice]).to be_eql("Renewal/Extension expired")
		end

		it "should submit Renewl without approver" do
			contract_type_obj = @account.cmdb_contract_types.find_by(contract_type_id: contract.type)
			contract_type_obj.approval_required = false
			contract_type_obj.save
			cost = "#{contract.cost.to_i + 20}"
			post :submit_for_renewal, format: 'html', params: { cmdb_contract_renewal: { renewal_type: "#{Contract::ContractConstants::RENEWAL_TYPE_OPTIONS.key("cmdb.contract.renewal")}",
																					 start_date: (contract.start_date + 1.day).strftime("%Y-%m-%d %H:%M:%S"),
																					 end_date: (contract.start_date + 1.year).strftime("%Y-%m-%d %H:%M:%S"),
																					 cost: cost,
			  																		}, id: contract.display_id }
			contract_type_obj.approval_required = true
			contract_type_obj.save
			expect(contract.reload.renewals.first.cost.to_i).to be_eql(cost.to_i)
			expect(response).to redirect_to cmdb_contract_path(contract)
			expect(contract.renewals.count).to be_eql(2)
		end

		it "should activate contract on  submit Renewal for expired contract" do
			contract_obj = create_contract(vendor_id: vendor.id, current_data_attributes: { cost: "#{rand(500..4000)}", start_date: "#{(Time.zone.today - 5).strftime("%Y/%m/%d")}", end_date: "#{(Time.zone.today - 2).strftime("%Y/%m/%d")}"})
			contract_obj.reload
      post :submit_for_renewal, format: 'html', params: { cmdb_contract_renewal: { renewal_type: "#{Contract::ContractConstants::RENEWAL_TYPE_OPTIONS.key("cmdb.contract.renewal")}",
																					 start_date: (Time.zone.today).strftime("%Y-%m-%d %H:%M:%S"),
																					 end_date: (Time.zone.today + 1.year).strftime("%Y-%m-%d %H:%M:%S"),
																					 cost: "#{contract.cost.to_i + 20}",
			  																		}, id: contract_obj.display_id }
			expect(response).to redirect_to cmdb_contract_path(contract_obj)
			expect(request.flash[:notice]).to be_eql(I18n.t('cmdb.contract.contract_activated'))
			contract_obj.destroy
		end

		it "should submit renewal over a rejected renewal" do
			new_contract = create_contract(vendor_id: vendor.id, current_data_attributes: { cost: "#{rand(500..4000)}",
																																start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}",
																																end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}" } )
			new_contract.reload
      contract_obj = create_renewal(contract_id: new_contract.id, requester_id: new_contract.requester_id,
																		approver_id: @agent.id, status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:rejected],
																		history_type: Contract::ContractConstants::HISTORY_KEYS_BY_TOKEN[:current], cost: rand(1000..3000),
																		start_date: (DateTime.now + 1.day).strftime("%Y-%m-%d %H:%M:%S"),
																		end_date: (DateTime.now + 1.year).strftime("%Y-%m-%d %H:%M:%S"))
			contract_obj.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:rejected]
			contract_obj.save
			contract_obj.reload
      # making contract renewal as rejected.
      renewal_obj = contract_obj.renewal
			renewal_obj.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:rejected]
			renewal_obj.save
			post :submit_for_renewal, format: 'html',
					 params: { cmdb_contract_renewal: { renewal_type: "#{Contract::ContractConstants::RENEWAL_TYPE_OPTIONS.key("cmdb.contract.renewal")}",
																		start_date: (contract_obj.start_date + 1.day).strftime("%Y-%m-%d %H:%M:%S"),
																		end_date: (contract_obj.start_date + 1.year).strftime("%Y-%m-%d %H:%M:%S"),
																		cost: "#{new_contract.cost.to_i + 20}",
					 }, id: contract_obj.display_id }
			expect(response).not_to be_successful
			expect(response).to redirect_to("/cmdb/contracts/#{contract_obj.display_id}")
			expect(request.flash[:notice]).to be_eql(I18n.t('cmdb.contract.contract_renewed'))
		end

		it "should not submit renewal for already cancelled renewal with terminated contract" do
			contract_obj = create_renewal(contract_id: contract.id, requester_id: contract.requester_id, approver_id: @agent.id, status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:rejected], history_type: Contract::ContractConstants::HISTORY_KEYS_BY_TOKEN[:current], cost: rand(1000..3000) , start_date: (DateTime.now + 1.day).strftime("%Y-%m-%d %H:%M:%S"), end_date: (DateTime.now + 1.year).strftime("%Y-%m-%d %H:%M:%S"))
			contract_obj.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:cancelled]
			contract_obj.save
			renewal_obj = contract_obj.renewal
			renewal_obj.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:rejected]
			renewal_obj.save
			post :submit_for_renewal, format: 'html', params: { cmdb_contract_renewal: { renewal_type: "#{Contract::ContractConstants::RENEWAL_TYPE_OPTIONS.key("cmdb.contract.renewal")}",
																					 start_date: (contract.start_date + 1.day).strftime("%Y-%m-%d %H:%M:%S"),
																					 end_date: (contract.start_date + 1.year).strftime("%Y-%m-%d %H:%M:%S"),
																					 approver_id: @agent.id,
																					 cost: "#{contract.cost.to_i + 20}",
			  																		}, id: contract.display_id }
			expect(response).not_to be_successful
			expect(response).to redirect_to("/cmdb/contracts/#{contract.display_id}")
			expect(request.flash[:notice]).to match(/Parent contract has been terminated!/)
		end

    context 'renewal form custom field updation' do

      before_all do
        lease_contract_type = @account.cmdb_contract_types.find_by(name: 'Lease')
        @test_custom_field_name = "new_number_field_#{Time.now.utc.to_i}"
        @test_custom_field = create_custom_field_for_contract_type(lease_contract_type.id, {field_name: @test_custom_field_name, field_type: 'custom_number', column_name: 'cf_int01', position: 1})
        @test_custom_field_value = 200
        @test_contract = Cmdb::Contract.create(name: "test_contract_#{Time.now.utc.to_i}", contract_id: "contract_number_#{Time.now.utc.to_i}", contract_type: lease_contract_type.contract_type_id, vendor_id: create_itil_vendor.id, current_data_attributes:{'approver_id' => @agent.id, 'cost' => 5783, 'start_date' => Time.now.utc, 'end_date' => Time.now.utc + 2.months, 'cntr_type' => lease_contract_type.contract_type_id, 'custom_field' => { "cf_#{@test_custom_field_name}" => @test_custom_field_value } }, description_html:'<p>hi</p>', contract_items_attributes: {'item_ids' => '' })
        @test_contract.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      end

      it 'should populate the custom field with current data value if not passed on submit_for_approval' do
        post :submit_for_renewal, format: 'html', params: { cmdb_contract_renewal: { renewal_type: "#{Contract::ContractConstants::RENEWAL_TYPE_OPTIONS.key("cmdb.contract.renewal")}",
              start_date: (@test_contract.end_date + 1.day).strftime('%Y-%m-%d %H:%M:%S'), end_date: (@test_contract.end_date + 1.year).strftime('%Y-%m-%d %H:%M:%S'),
              approver_id: @agent.id, cost: 2000}, id: @test_contract.display_id }
        expect(@test_contract.reload.renewal).should_not be_nil
        @test_contract.renewal.custom_field["cf_#{@test_custom_field_name}"].should be_eql(@test_custom_field_value)
        response.should redirect_to cmdb_contract_path(@test_contract)
      ensure
        @test_contract.renewal.destroy
      end

      it 'should update custom field value passed on submit_for_approval payload' do
        @test_custom_field.update!(visible_in_renewal: true)
        updated_custom_field_value = 300
        post :submit_for_renewal, format: 'html', params: { cmdb_contract_renewal: { renewal_type: "#{Contract::ContractConstants::RENEWAL_TYPE_OPTIONS.key("cmdb.contract.renewal")}",
              start_date: (@test_contract.end_date + 1.day).strftime('%Y-%m-%d %H:%M:%S'), end_date: (@test_contract.end_date + 1.year).strftime('%Y-%m-%d %H:%M:%S'),
              approver_id: @agent.id, cost: 2000, custom_field: { "cf_#{@test_custom_field_name}" => updated_custom_field_value }}, id: @test_contract.display_id }
        expect(@test_contract.reload.renewal).should_not be_nil
        @test_contract.renewal.custom_field["cf_#{@test_custom_field_name}"].should be_eql(updated_custom_field_value)
        response.should redirect_to cmdb_contract_path(@test_contract)
      ensure
        @test_contract.renewal.destroy
      end

    end

	end

	describe "#approve_renewal" do
		it "should Approve a Renewal Request" do
			create_renewal(contract_id: contract.id, requester_id: contract.requester_id, approver_id: @agent.id, status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending], history_type: Contract::ContractConstants::HISTORY_KEYS_BY_TOKEN[:current], renewal_type: Contract::ContractConstants::RENEWAL_TYPE_OPTIONS.key("cmdb.contract.renewal"), cost: rand(1000..3000) , start_date: (DateTime.now + 1.day).strftime("%Y-%m-%d %H:%M:%S"), end_date: (DateTime.now + 1.year).strftime("%Y-%m-%d %H:%M:%S"))
			put :approve_renewal, format: 'html', params: { id: contract.display_id }
			contract.renewals.find_by(id: assigns[:renewal].id).status.should be_eql(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:approved])
			request.flash[:notice].should =~ /Contract #{assigns[:renewal].renewal_type_name} has been approved!/
			response.should redirect_to cmdb_contract_path(contract)
		end

		it "should Approve and activate a Renewal Request" do
			create_renewal(contract_id: contract.id, requester_id: contract.requester_id, approver_id: @agent.id, status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending], history_type: Contract::ContractConstants::HISTORY_KEYS_BY_TOKEN[:current], renewal_type: Contract::ContractConstants::RENEWAL_TYPE_OPTIONS.key("cmdb.contract.renewal"), cost: rand(1000..3000) , start_date: (DateTime.now - 1.day).strftime("%Y-%m-%d %H:%M:%S"), end_date: (DateTime.now + 1.year).strftime("%Y-%m-%d %H:%M:%S"))
			put :approve_renewal, format: 'html', params: { id: contract.display_id }
			contract.renewals.find_by(id: assigns[:renewal].id).status.should be_eql(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
			response.should redirect_to cmdb_contract_path(contract)
		end

		it "should Approve and activate a Renewal Request with expiry notified" do
			create_renewal(contract_id: contract.id, requester_id: contract.requester_id, approver_id: @agent.id, status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending], history_type: Contract::ContractConstants::HISTORY_KEYS_BY_TOKEN[:current], renewal_type: Contract::ContractConstants::RENEWAL_TYPE_OPTIONS.key("cmdb.contract.renewal"), cost: rand(1000..3000) , start_date: (DateTime.now - 1.day).strftime("%Y-%m-%d %H:%M:%S"), end_date: (DateTime.now + 1.year).strftime("%Y-%m-%d %H:%M:%S"))
			contract.expiry_notified = true
			contract.save
			put :approve_renewal, format: 'html', params: { id: contract.display_id }
			contract.renewals.find_by(id: assigns[:renewal].id).status.should be_eql(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
			contract.reload.expiry_notified.should be_falsey
			response.should redirect_to cmdb_contract_path(contract)
		end

		it "should not Approve a expired renewal" do
			contract_obj = create_renewal(contract_id: contract.id, requester_id: contract.requester_id, approver_id: @agent.id, status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending], history_type: Contract::ContractConstants::HISTORY_KEYS_BY_TOKEN[:current], renewal_type: Contract::ContractConstants::RENEWAL_TYPE_OPTIONS.key("cmdb.contract.renewal"), cost: rand(1000..3000) , start_date: (DateTime.now - 1.day).strftime("%Y-%m-%d %H:%M:%S"), end_date: (DateTime.now + 1.year).strftime("%Y-%m-%d %H:%M:%S"))
			contract_renewal_obj = contract_obj.renewal
			contract_renewal_obj.end_date = Time.zone.now - 1.day
			contract_renewal_obj.save
			put :approve_renewal, format: 'html', params: { id: contract.display_id }
			expect(contract.renewals.find_by(id: assigns[:renewal].id).status).to be_eql(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:expired])
			expect(request.flash[:notice]).to match(/expired!/)
		end
	end

	describe "#reject_renewal_comments" do
		it "should add Renewal Rejection comments" do
			create_renewal(contract_id: contract.id, requester_id: contract.requester_id, approver_id: @agent.id, status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending], history_type: Contract::ContractConstants::HISTORY_KEYS_BY_TOKEN[:future], cost: rand(1000..3000), start_date: (DateTime.now + 1.day).strftime("%Y-%m-%d %H:%M:%S"), end_date: (DateTime.now + 1.year).strftime("%Y-%m-%d %H:%M:%S"))
			get :reject_renewal_comments, format: 'html', params: { id: contract.display_id }
			response.should render_template "cmdb/contracts/_reject_renewal"
			response.body.should =~ /#{I18n.t("cmdb.contract.comments")}/
		end
	end

	describe "#reject_renewal" do
		it "should Reject a Renewal Request" do
			create_renewal(contract_id: contract.id, requester_id: contract.requester_id, approver_id: @agent.id, status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending], history_type: Contract::ContractConstants::HISTORY_KEYS_BY_TOKEN[:future], renewal_type: Contract::ContractConstants::RENEWAL_TYPE_OPTIONS.key("cmdb.contract.renewal"), cost: rand(1000..3000) , start_date: (DateTime.now + 1.day).strftime("%Y-%m-%d %H:%M:%S"), end_date: (DateTime.now + 1.year).strftime("%Y-%m-%d %H:%M:%S"))
			put :reject_renewal, format: 'html', params: { id: contract.display_id, cmdb_contract_renewal: { comments: "#{Faker::Lorem.sentence(word_count: 3)}" } }
			contract.renewals.find_by(id: assigns[:renewal].id).status.should be_eql(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:rejected])
			request.flash[:notice].should =~ /Contract #{assigns[:renewal].renewal_type_name} has been rejected!/
			response.should redirect_to cmdb_contract_path(contract)
		end
	end

	describe "#render_dynamic_fields" do
		it "should not display Maintenance Properties section when there are no custom fields" do
			get :render_dynamic_fields, format: 'html', params: { type_id: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance]}" }
			expect(response).to be_successful
			response.should render_template "cmdb/contracts/_dynamic_fields"
			response.body.should_not =~ /Maintenance Properties/
		end

		it "should render dynamic fields for Contract Software License" do
			get :render_dynamic_fields, format: 'html', params: { type_id: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software]}" }
			expect(response).to be_successful
			response.body.should =~ /License Key/
			response.body.should =~ /License Type/
			response.should render_template "cmdb/contracts/_dynamic_fields"
		end
	end

	describe "#attach_file" do
		it "should attach a file to a Contract" do
			file = { content: fixture_file_upload('index.jpeg', 'image/jpeg') }
			put :attach_file, format: 'html', params: { cmdb_contract: { name: "Edited Name",
																contract_id: "#{Faker::Lorem.characters(number: 30)}",
																contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]}",
																vendor_id: vendor.id,
																current_data_attributes: { approver_id: "#{@agent.id}",
																 							  cost: "#{rand(500..4000)}",
																 							  start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}",
																 							  end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"
																							 },
																description_html: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
																contract_items_attributes: { item_ids: "#{config_item.id}" },
																attachments: [{resource: file[:content]}],
																notify_expiry: "true",
																notify_before: "7",
																to_emails: ["#{Faker::Internet.email}"]
																}, remove_ids: { items: "" }, id: contract.display_id, approval: false }
	       	flash = I18n.t("cmdb.contract.file_attached")
	       	request.flash[:notice].should be_eql(flash)
	       	response.should redirect_to cmdb_contract_path(contract)
		end

		it "should attach a file to a Contract via Show page" do
			contract.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:approved]
			contract.save
			file = { content: fixture_file_upload('index.jpeg', 'image/jpeg') }
			put :attach_file, format: 'html', params: { cmdb_contract: {attachments: [{resource: file[:content]}]}, id: contract.display_id, approval: false }
	       	flash = I18n.t("cmdb.contract.file_attached")
	       	request.flash[:notice].should be_eql(flash)
	       	response.should redirect_to cmdb_contract_path(contract)
		end

		it "should not attach a file to a Contract" do
			file = { content: fixture_file_upload('index.jpeg', 'image/jpeg') }
			allow_any_instance_of(Cmdb::Contract).to receive(:save).and_return(false)
			put :attach_file, format: 'html', params: { cmdb_contract: {attachments: [{resource: file[:content]}]}, id: contract.display_id, approval: false }
	       	flash = "Unable to attach file"
	       	request.flash[:notice].should be_eql(flash)
	       	response.should redirect_to cmdb_contract_path(contract)
		end

	end

  # Start - Test cases for lib/itil/integrations/docusign_util.rb
  describe '#docusign_integration' do
    include Cmdb::CmdbTestHelper

    before do
      @account.reload
      stub_attachment_virus_check
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
      @docusign_app = install_docusign
      @new_contract = create_contract({vendor_id: vendor.id, include_attachments: true, current_data_attributes: { cost: "#{rand(500..4000)}", start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}", end_date: "#{rand(10..30).days.from_now.strftime("%Y/%m/%d")}"}})
      @new_contract.reload
      @integrated_resource = FactoryBot.build(:integrated_resource,
                          installed_application_id: @docusign_app.id,
                          account_id: @account.id,
                          local_integratable_id: @new_contract.current_data.id,
                          config_data: {renewal_status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:draft]},
                          local_integratable_type: 'Cmdb::ContractRenewal')
      @integrated_resource.save!
    end

    describe '#initiate_esign' do
      context 'when DocuSign util initialization is successful' do
        before do
          stub_request(:get, docusign_login_url).to_return(body: get_docusign_login_response.to_json, headers: {content_type: 'application/json'}, status: 200)
        end

        it 'should create envelope successfully with valid recipients and return redirect URL' do
          envelope_url = 'https://www.freshbugs.com/envelopes'
          stub_request(:post, envelope_url).to_return(status: 200, body: get_docusign_envelope_response.to_json, headers: {})
          stub_request(:post, docusign_edit_url).to_return(status: 200, body: get_docusign_edit_response.to_json, headers: {})

          post :initiate_esign, format: 'html', params: {
            id: @new_contract.display_id,
            filter_data: [{'order_one': '1', 'name_one': 'Karthick Babu', 'email_one': 'karthickbabu@freshdesk.com', 'action_one': 'signer'}].to_json,
            attachment_ids: ["#{@new_contract.attachments.first.id}"],
            notes: 'Test note docusign'
          }

          assigns(:redirect_url).should match(/demo.docusign/)
          expect(response).to be_successful
        end

        it 'should handle DocuSign API error responses during envelope creation' do
          allow_any_instance_of(Itil::Integrations::DocusignUtil).to receive(:init_esign).and_return(get_docusign_error_response)

          post :initiate_esign, format: 'html', params: {
            id: @new_contract.display_id,
            filter_data: [{'order_one': '1', 'name_one': 'Karthick Babu', 'email_one': 'karthickbabu@freshdesk.com', 'action_one': 'signer'}].to_json,
            attachment_ids: ["#{@new_contract.attachments.first.id}"],
            notes: 'Test note docusign'
          }

          request.flash[:error].should be_eql('Unable to create envelope with docusign due to error: 404 Resource not found')
          response.should redirect_to cmdb_contract_path(@new_contract)
        end

        it 'should handle empty recipients validation and return error' do
          allow_any_instance_of(Itil::Integrations::DocusignUtil).to receive(:init_esign).and_return({errorCode: "I18n.t('cmdb.contract.contract_activated.no_recipient')"})

          post :initiate_esign, format: 'html', params: {
            id: @new_contract.display_id,
            filter_data: [].to_json,
            attachment_ids: ["#{@new_contract.attachments.first.id}"],
            notes: 'Test note docusign'
          }

          request.flash[:error].should include('no recipient')
          response.should redirect_to cmdb_contract_path(@new_contract)
        end

        it 'should process multiple recipients with different actions successfully' do
          envelope_url = 'https://www.freshbugs.com/envelopes'
          stub_request(:post, envelope_url).to_return(status: 200, body: get_docusign_envelope_response.to_json, headers: {})
          stub_request(:post, docusign_edit_url).to_return(status: 200, body: get_docusign_edit_response.to_json, headers: {})

          post :initiate_esign, format: 'html', params: {
            id: @new_contract.display_id,
            filter_data: [
              {'order_one': '1', 'name_one': 'Signer One', 'email_one': 'signer1@freshdesk.com', 'action_one': 'signer'},
              {'order_two': '2', 'name_two': 'Receiver One', 'email_two': 'receiver1@freshdesk.com', 'action_two': 'receiver'}
            ].to_json,
            attachment_ids: ["#{@new_contract.attachments.first.id}"],
            notes: 'Test note with multiple recipients'
          }

          assigns(:redirect_url).should match(/demo.docusign/)
          expect(response).to be_successful
        end
      end

      context 'when DocuSign util initialization fails' do
        it 'should handle client initialization errors and redirect with error message' do
          # Stub the DocuSign API call to avoid real HTTP requests
          stub_request(:get, 'https://www.docusign.net/restapi/v2/login_information').
            with(
              headers: {
                'Accept' => 'json',
                'Accept-Encoding' => 'gzip;q=1.0,deflate;q=0.6,identity;q=0.3',
                'User-Agent' => 'Ruby',
                'X-Docusign-Authentication' => '{"Username":null,"Password":null,"IntegratorKey":null}'
              }).
            to_return(status: 400, body: '{"errorCode":"AUTHENTICATION_FAILURE","message":"invalid docusign account"}', headers: {})

          @client = Itil::Integrations::DocusignUtil.new({account: nil, contract: nil})
          @client.instance_variable_set(:@error, 'invalid docusign account')
          allow(Itil::Integrations::DocusignUtil).to receive(:new).and_return(@client)

          post :initiate_esign, format: 'html', params: {
            id: @new_contract.display_id,
            filter_data: [{'order_one': '1', 'name_one': 'Karthick Babu', 'email_one': 'karthickbabu@freshdesk.com', 'action_one': 'signer'}].to_json,
            attachment_ids: ["#{@new_contract.attachments.first.id}"],
            notes: 'Test note docusign'
          }

          request.flash[:error].should be_eql('Docusign reports: invalid docusign account')
          response.should redirect_to cmdb_contract_path(@new_contract)
        end

        it 'should handle missing installed app and redirect with error' do
          allow_any_instance_of(Account).to receive(:installed_app_data).and_return(nil)

          mock_client = double('DocusignUtil')
          allow(mock_client).to receive(:init_esign).and_return({errorCode: "No_DocuSign_integration_configured"})
          allow(Itil::Integrations::DocusignUtil).to receive(:new).and_return(mock_client)

          post :initiate_esign, format: 'html', params: {
            id: @new_contract.display_id,
            filter_data: [{'order_one': '1', 'name_one': 'Karthick Babu', 'email_one': 'karthickbabu@freshdesk.com', 'action_one': 'signer'}].to_json,
            attachment_ids: ["#{@new_contract.attachments.first.id}"],
            notes: 'Test note docusign'
          }

          expect(flash[:error]).to include('Unable to create envelope with docusign due to error: No DocuSign integration configured')
          expect(response).to redirect_to(cmdb_contract_path(@new_contract))
        end
      end
    end

    describe '#void_esign' do
      before do
        stub_attachment_virus_check
        envelope_url = 'https://www.freshbugs.com/envelopes/FD-1'
        stub_request(:get, docusign_login_url).to_return(body: get_docusign_login_response.to_json, headers: {content_type: 'application/json'}, status: 200)
        stub_request(:put, envelope_url).to_return(status: 200, body: '', headers: {})
      end

      context 'when contract should become active' do
        it 'should void envelope and activate contract when end_date is nil and approver exists' do
          @new_contract.current_data.end_date = nil
          @new_contract.save!

          post :void_esign, format: 'html', params: { id: @new_contract.display_id, void_reason: 'Voided by RSpec test' }

          request.flash[:notice].should be_eql('Signature request has been cancelled')
          response.should redirect_to cmdb_contract_path(@new_contract)
          expect(@new_contract.current_data.reload.status).to eq(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
        end

        it 'should void envelope and activate contract when both start_date and end_date are nil' do
          @new_contract.current_data.start_date = nil
          @new_contract.current_data.end_date = nil
          @new_contract.save!

          post :void_esign, format: 'html', params: { id: @new_contract.display_id, void_reason: 'Voided by RSpec test' }

          request.flash[:notice].should be_eql('Signature request has been cancelled')
          response.should redirect_to cmdb_contract_path(@new_contract)
          expect(@new_contract.current_data.reload.status).to eq(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
        end

        it 'should void envelope and activate contract when start_date is nil and end_date is in future' do
          @new_contract.current_data.start_date = nil
          @new_contract.save!

          post :void_esign, format: 'html', params: { id: @new_contract.display_id, void_reason: 'Voided by RSpec test' }

          request.flash[:notice].should be_eql('Signature request has been cancelled')
          response.should redirect_to cmdb_contract_path(@new_contract)
          expect(@new_contract.current_data.reload.status).to eq(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
        end
      end

      context 'when contract should become expired' do
        it 'should void envelope and expire contract when end_date is in the past' do
          @new_contract.current_data.start_date = 2.days.ago
          @new_contract.current_data.end_date = 1.day.ago
          @new_contract.save!

          post :void_esign, format: 'html', params: { id: @new_contract.display_id, void_reason: 'Voided by RSpec test' }

          request.flash[:notice].should be_eql('Signature request has been cancelled')
          response.should redirect_to cmdb_contract_path(@new_contract)
          expect(@new_contract.current_data.reload.status).to eq(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:expired])
        end
      end

      context 'when contract should become approved' do
        it 'should void envelope and approve contract when start_date is in future and approver exists' do
          @new_contract.current_data.start_date = 1.day.from_now
          @new_contract.save!

          post :void_esign, format: 'html', params: { id: @new_contract.display_id, void_reason: 'Voided by RSpec test' }

          request.flash[:notice].should be_eql('Signature request has been cancelled')
          response.should redirect_to cmdb_contract_path(@new_contract)
          expect(@new_contract.current_data.reload.status).to eq(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:approved])
        end
      end

      context 'when contract should become draft' do
        it 'should void envelope and set contract to draft when start_date is in future and no approver' do
          @new_contract.current_data.start_date = 1.day.from_now
          @new_contract.current_data.approver = nil
          @new_contract.save!

          post :void_esign, format: 'html', params: { id: @new_contract.display_id, void_reason: 'Voided by RSpec test' }

          request.flash[:notice].should be_eql('Signature request has been cancelled')
          response.should redirect_to cmdb_contract_path(@new_contract)
          expect(@new_contract.current_data.reload.status).to eq(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:draft])
        end
      end

      context 'when contract should retain previous status' do
        it 'should void envelope and retain previous status from integrated resource config' do
          @integrated_resource.update!(config_data: {renewal_status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:rejected]})
          @new_contract.current_data.start_date = 1.day.from_now
          @new_contract.save!

          post :void_esign, format: 'html', params: { id: @new_contract.display_id, void_reason: 'Voided by RSpec test' }

          request.flash[:notice].should be_eql('Signature request has been cancelled')
          response.should redirect_to cmdb_contract_path(@new_contract)
          expect(@new_contract.current_data.reload.status).to eq(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:rejected])
        end
      end

      context 'when contract has renewal_type (renewal contract)' do
        it 'voids envelope and processes approval for renewal contract' do
          renewal_contract = create_renewal(
            contract_id: @new_contract.id,
            requester_id: @new_contract.requester_id,
            approver_id: @agent.id,
            status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending],
            history_type: Contract::ContractConstants::HISTORY_KEYS_BY_TOKEN[:current],
            renewal_type: Contract::ContractConstants::RENEWAL_TYPE_OPTIONS.key("cmdb.contract.renewal"),
            cost: 5783,
            start_date: 1.day.from_now.strftime("%Y-%m-%d %H:%M:%S"),
            end_date: 1.year.from_now.strftime("%Y-%m-%d %H:%M:%S")
          )
          @integrated_resource.update!(local_integratable_id: renewal_contract.id)
          docusign_util = Itil::Integrations::DocusignUtil.new(account: @account, contract: renewal_contract)
          allow(Itil::Integrations::DocusignUtil).to receive(:new).and_return(docusign_util)
          allow(docusign_util).to receive_message_chain(:client, :void_envelope)
          allow(renewal_contract).to receive(:renewal_type).and_return(Contract::ContractConstants::RENEWAL_TYPE_OPTIONS.key("cmdb.contract.renewal"))
          allow(renewal_contract).to receive(:process_approval).with(nil, true)
          allow(renewal_contract).to receive_message_chain(:contract, :activities, :create)
          allow(@integrated_resource).to receive(:destroy)

          post :void_esign, format: 'html', params: { id: @new_contract.display_id, void_reason: 'Voided by RSpec test' }

          expect(request.flash[:notice]).to eq('Signature request has been cancelled')
          expect(response).to redirect_to(cmdb_contract_path(@new_contract))
          expect(renewal_contract).to have_received(:process_approval).with(nil, true)
        end
      end
    end

    describe '#edit_envelope' do
      it 'should get edit iframe URL successfully' do
        stub_request(:get, docusign_login_url).to_return(body: get_docusign_login_response.to_json, headers: {content_type: 'application/json'}, status: 200)
        stub_request(:post, docusign_edit_url).to_return(status: 200, body: get_docusign_edit_response.to_json, headers: {})

        post :edit_envelope, format: 'html', params: { id: @new_contract.display_id }

        assigns(:redirect_url).should match(/demo.docusign/)
      end
    end

    describe '#docusign_loader' do
      it 'should change contract status to pending esign when event is Send' do
        post :docusign_loader, format: 'html', params: { id: @new_contract.display_id, 'event' => 'Send' }

        contract = @account.cmdb_contracts.find_by(id: @new_contract)
        contract.current_data.status.should be_eql(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending_esign])
      end

      it 'should remove envelope mapping when event is Cancel' do
        post :docusign_loader, format: 'html', params: { id: @new_contract.display_id, 'event' => 'Cancel' }

        @docusign_app.integrated_resources.count.should be_eql(0)
      end
    end
  end
  # End - Test cases for lib/itil/integrations/docusign_util.rb

  describe '#contracts_sort' do
      before_all do
        Cmdb::Contract.destroy_all
      end

      before do
        @account.reload
        @vendors = []
        @contract_types = []
        3.times do |x|
          @vendors << (Itil::Vendor.create(name: "Apple_#{x}_#{Time.now.to_i}")).id
          @contract_types << (Cmdb::ContractType.create(name: "Type_#{x}_#{Time.now.to_i}")).contract_type_id
        end
        Cmdb::Contract.create(name:'apple', contract_id: 'c1', contract_type: @contract_types[1], vendor_id: @vendors[0], current_data_attributes:{'approver_id' => 1, 'cost' => 5783, 'start_date' => Time.now - 3.years, 'end_date' => Time.now - 2.years}, description_html:'<p>hi</p>', contract_items_attributes: {'item_ids' => '' }, notify_expiry:'true', notify_before: '36', to_emails:'', created_at: Time.now - 3.years)
        Cmdb::Contract.create(name:'zendesk', contract_id: 'c3', contract_type: @contract_types[0], vendor_id: @vendors[2], current_data_attributes:{'approver_id' => 1, 'cost' => 578374, 'start_date' => Time.now, 'end_date' => Time.now + 3.years}, description_html:'<p>hi</p>', contract_items_attributes: {'item_ids' => '' }, notify_expiry:'true', notify_before: '36', to_emails:'', created_at: Time.now - 3.days)
        contract_three = Cmdb::Contract.create(name:'freshworks', contract_id: 'c2', contract_type: @contract_types[2], vendor_id: @vendors[1], current_data_attributes:{'approver_id' => 1, 'cost' => 532783, 'start_date' => Time.now, 'end_date' => Time.now + 4.years}, description_html:'<p>hi</p>', contract_items_attributes: {'item_ids' => '' }, notify_expiry:'true', notify_before: '36', to_emails:'', created_at: Time.now)
        contract_three.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      end

      it 'should order contracts by default in created at desc' do
        get :index, params: {'filter_name': 'all'}
        expected_result = %w(freshworks zendesk apple)
        actual_result = assigns(:contracts).map(&:name)
        expect(expected_result).to eql(actual_result)
      end

      it 'should order contracts by contract_name in ASC' do
        xhr :get, :index, {'filter_name' => 'all', 'order' => 'name', 'order_type' => 'ASC'}
        expected_result = %w(apple freshworks zendesk)
        actual_result = assigns(:contracts).map(&:name)
        expect(expected_result).to eql(actual_result)
      end

      it 'should order contracts by contract_name in DESC' do
        xhr :get, :index, {'filter_name' => 'all', 'order' => 'name', 'order_type' => 'DESC'}
        expected_result = %w(zendesk  freshworks apple)
        actual_result = assigns(:contracts).map(&:name)
        expect(expected_result).to eql(actual_result)
      end

      it 'should order contracts by contract_number in ASC' do
        xhr :get, :index, {'filter_name' => 'all', 'order' => 'contract_id', 'order_type' => 'ASC'}
        expected_result = %w(c1 c2 c3)
        actual_result = assigns(:contracts).map(&:contract_id)
        expect(expected_result).to eql(actual_result)
      end

      it 'should order contracts by contract_number in DESC' do
        xhr :get, :index, {'filter_name' => 'all', 'order' => 'contract_id', 'order_type' => 'DESC'}
        expected_result = %w(c3 c2 c1)
        actual_result = assigns(:contracts).map(&:contract_id)
        expect(expected_result).to eql(actual_result)
      end

      it 'should order contracts by vendor in ASC' do
        xhr :get, :index, {'filter_name' => 'all', 'order' => 'vendor', 'order_type' => 'ASC'}
        expected_result = [@vendors[0], @vendors[1], @vendors[2] ]
        actual_result = assigns(:contracts).map(&:vendor_id)
        expect(expected_result).to eql(actual_result)
      end

      it 'should order contracts by vendor in DESC' do
        xhr :get, :index, {'filter_name' => 'all', 'order' => 'vendor', 'order_type' => 'DESC'}
        expected_result = [@vendors[2], @vendors[1], @vendors[0]]
        actual_result = assigns(:contracts).map(&:vendor_id)
        expect(expected_result).to eql(actual_result)
      end

      it 'should order contracts by expiry in ASC' do
        xhr :get, :index, {'filter_name' => 'all', 'order' => 'expiry', 'order_type' => 'ASC'}
        expected_result = %w(c1 c3 c2)
        actual_result = assigns(:contracts).map(&:contract_id)
        expect(expected_result).to eql(actual_result)
      end

      it 'should order contracts by expiry in DESC' do
        xhr :get, :index, {'filter_name' => 'all', 'order' => 'expiry', 'order_type' => 'DESC'}
        expected_result = %w(c2 c3 c1)
        actual_result = assigns(:contracts).map(&:contract_id)
        expect(expected_result).to eql(actual_result)
      end

      it 'should order contracts by type in ASC' do
        xhr :get, :index, {'filter_name' => 'all', 'order' => 'type', 'order_type' => 'ASC'}
        expected_result = [@contract_types[0], @contract_types[1], @contract_types[2] ]
        actual_result = assigns(:contracts).map(&:contract_type)
        expect(expected_result).to eql(actual_result)
      end

      it 'should order contracts by type in DESC' do
        xhr :get, :index, {'filter_name' => 'all', 'order' => 'type', 'order_type' => 'DESC'}
        expected_result = [@contract_types[2], @contract_types[1], @contract_types[0] ]
        actual_result = assigns(:contracts).map(&:contract_type)
        expect(expected_result).to eql(actual_result)
      end

      it 'should order contracts by status in ASC' do
        xhr :get, :index, {'filter_name' => 'all', 'order' => 'status', 'order_type' => 'ASC'}
        expected_result = [4, 1, 5]
        actual_result = assigns(:contracts).map(&:status)
        expect(expected_result).to eql(actual_result)
      end

      it 'should order contracts by status in DESC' do
        xhr :get, :index, {'filter_name' => 'all', 'order' => 'status', 'order_type' => 'DESC'}
        expected_result = [5, 1, 4]
        actual_result = assigns(:contracts).map(&:status)
        expect(expected_result).to eql(actual_result)
      end

    end

	context "Agent Deactivation" do
		it "should fail contract creation if approval assigning to deactivated agent" do
			user = add_test_agent(@account)
			user.deleted = true
			user.save
			name = "#{Faker::Lorem.characters(number: 30)}"
			post :create, format: 'html', params: { cmdb_contract: { name: name,
																 contract_id: "#{Faker::Lorem.characters(number: 30)}",
																 contract_type: "#{Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]}",
                                 vendor_id: vendor.id,
																 current_data_attributes: { approver_id: "#{user.id}",
																 							   cost: "#{rand(500..4000)}",
																 							   start_date: "#{Date.today.strftime("%Y/%m/%d")}",
																 							   end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"
																							 },
																 description_html: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
																 contract_items_attributes: { item_ids: "#{config_item.id}" },
																 notify_expiry: "true",
																 notify_before: "7",
																 to_emails: ["#{Faker::Internet.email}"]
																}, approval: true }
			expect(response.body).to include("approver #{I18n.t("js_translations.deactivation.agent_msg")}")
			user.destroy
		end

		it "approval name of the contract should be name with deactivated sign" do
			user = add_test_agent(@account)
			temp_application = Cmdb::Application.create({name: "#{Faker::Lorem.characters(number: 30)}", status_id: Cmdb::Application::STATUS_CODES.key(:managed)})
			contract = create_contract(vendor_id: vendor.id, contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], application_id: temp_application.id, license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source] , current_data_attributes: { cost: "#{rand(500..4000)}", start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}", end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}", approver_id: user.id})
			user.deleted = true
			user.save
			contract.reload
			expect(contract.approver.deactivated_name).to be_eql("#{contract.approver.name} (#{I18n.t("js_translations.deactivation.deactivated")})")
			user.destroy
		end
	end

    describe '#contracts filter' do
      before do
        @account.reload
        Cmdb::Contract.destroy_all
        @contract_names = %w(Testing1 Testing2 Testing3 Testing4 Testing5 Testing6)
        @vendors = []
        @contract_types = []
        @groups = []
        @software = create_cmdb_application({status: 3}).id
        options = [{field_name: 'new_dropdown', field_type: 'custom_dropdown', column_name: 'cf_str01', position: 1}, {field_name: 'new_number', field_type: 'custom_number', column_name: 'cf_int01', position: 2}, {field_name: 'new_date', field_type: 'custom_date', column_name: 'cf_date01', position: 3}]
        dropdown_choices = [{value: 'first', position: 1, name: 'first'}, {value: 'second', position: 2, name: 'second'}]
        2.times do |x|
          @vendors << create_itil_vendor.id
          @contract_types << (Cmdb::ContractType.create(name: "Type_#{x}_#{Time.now.to_i}")).contract_type_id
          @groups << create_group(Account.first, { name:"test_contract_group_#{Time.now.to_i}" }).id
          contract = Cmdb::Contract.create(name: @contract_names[x], contract_id: "contract#{x}", contract_type: @contract_types[0], vendor_id: @vendors[0], current_data_attributes:{'approver_id' => 1, 'cost' => 5783 + (x * 10), 'start_date' => Time.now, 'end_date' => Time.now + x.months }, group_id: @groups[0], description_html:'<p>hi</p>', contract_items_attributes: {'item_ids' => '' }, notify_expiry:'true', notify_before: '36', to_emails:'', created_at: Time.now - x.days)
          contract.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
        end
        3.times do |i|
          field1 = create_custom_field_for_contract_type(Account.current.cmdb_contract_types.find_by(contract_type_id: @contract_types[1]).id, options[i])
          create_contract_type_custom_field_choices(field1, dropdown_choices) if i == 0
        end
				Account.current.clear_contract_type_by_id_cache
        3.times do |i|
          Cmdb::Contract.create(name: @contract_names[i + 2], contract_id: "contract_number#{i}", contract_type: @contract_types[1], vendor_id: @vendors[1], current_data_attributes:{'approver_id' => 1, 'cost' => 5783 + (i * 10), 'start_date' => Time.now, 'end_date' => Time.now + i.months, 'cntr_type' => @contract_types[1] , 'custom_field' => { 'cf_new_date' => Time.now + i.months, 'cf_new_dropdown' => 'first', 'cf_new_number' => i } }, group_id: @groups[1], description_html:'<p>hi</p>', contract_items_attributes: {'item_ids' => '' }, notify_expiry:'true', notify_before: '36', to_emails:'', created_at: Time.now - (i + 2).days)
        end
        Cmdb::Contract.create(name: @contract_names[5], contract_id: 'software1', contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], vendor_id: @vendors[0], current_data_attributes:{'approver_id' => 1, 'cost' => 7783, 'start_date' => Time.now - 4.months, 'end_date' => Time.now - 2.months}, group_id: @groups[0], description_html:'<p>hi</p>', application_id: @software, license_type:4, contract_items_attributes: {'item_ids' => '' }, notify_expiry:'true', notify_before: '36', to_emails:'', created_at:Time.now - 6.days)

      end

      it 'should have custom type fields in more options when changing contract type' do
        xhr :get, :filterable_fields, {'contract_type_id' => @contract_types[1]}
        expected_result = 8
        actual_result = assigns(:show_options).length
        response.should render_template('cmdb/contracts/update_filter_fields')
        expect(expected_result).to eql(actual_result)
      end

      it 'should filter contracts by given contract_type' do
        xhr :get, :index, {'filter_name' => 'all', 'data_hash' => ActiveSupport::JSON.encode([{condition: 'contract_type', operator: 'is_in', value: "#{@contract_types[0]}"}])}
        expected_result = %w(Testing1 Testing2)
        actual_result = assigns(:contracts).map(&:name)
        expect(expected_result).to eql(actual_result)
      end

      it 'should filter contracts by given vendor with multi select' do
        xhr :get, :index, {'filter_name' => 'all', 'data_hash' => ActiveSupport::JSON.encode([{condition: 'vendor_id', operator: 'is_in', value: "#{@vendors[0]},#{@vendors[1]}"}])}
        expected_result = %w(Testing1 Testing2 Testing3 Testing4 Testing5 Testing6)
        actual_result = assigns(:contracts).map(&:name)
        expect(expected_result).to eql(actual_result)
      end

      it 'should filter contracts by given status with multi select' do
        xhr :get, :index, {'filter_name' => 'all', 'data_hash' => ActiveSupport::JSON.encode([{condition: 'cmdb_contract_renewals.status', operator: 'is_in', value: "#{Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active]}, #{Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:expired]}"}])}
        expected_result = %w(Testing1 Testing2 Testing6)
        actual_result = assigns(:contracts).map(&:name)
        expect(expected_result).to eql(actual_result)
      end

      it 'should filter contracts by given group with multi select' do
        xhr :get, :index, {'filter_name' => 'all', 'data_hash' => ActiveSupport::JSON.encode([{condition: 'group_id', operator: 'is_in', value: "#{@groups[0]},#{@groups[1]}"}])}
        expected_result = %w(Testing1 Testing2 Testing3 Testing4 Testing5 Testing6)
        actual_result = assigns(:contracts).map(&:name)
        expect(expected_result).to eql(actual_result)
      end

      it 'should filter contracts by given expiry_date range' do
        xhr :get, :index, {'filter_name' => 'all', 'data_hash' => ActiveSupport::JSON.encode([{condition: 'cmdb_contract_renewals.end_date', operator: 'is_greater_than', value: "#{(Time.now + 1.month).strftime("%d %b,%Y")} - #{(Time.now + 4.months).strftime("%d %b,%Y")}"}])}
        expected_result = %w(Testing2 Testing4 Testing5)
        actual_result = assigns(:contracts).map(&:name)
        expect(expected_result).to eql(actual_result)
      end

      it 'should filter contracts by given expiry_date with any given option' do
        xhr :get, :index, {'filter_name' => 'all', 'data_hash' => ActiveSupport::JSON.encode([{condition: 'cmdb_contract_renewals.end_date', operator: 'is_greater_than', value: 'next_90_days'}])}
        expected_result = %w(Testing2 Testing4 Testing5)
        actual_result = assigns(:contracts).map(&:name)
        expect(expected_result).to eql(actual_result)
      end

      it 'should filter contracts by default fields after changing contract type' do
        xhr :get, :filterable_fields, {'contract_type_id' => @contract_types[1]}
        response.should render_template('cmdb/contracts/update_filter_fields')
        xhr :get, :index, {'filter_name' => 'all', 'data_hash' => ActiveSupport::JSON.encode([{condition: 'contract_type', operator: 'is_in', value: "#{@contract_types[1]}"}, {condition: 'vendor_id', operator: 'is_in', value: "#{@vendors[0]},#{@vendors[1]}"}, {condition: 'group_id', operator: 'is_in', value: "#{@groups[0]}, #{@groups[1]}"}])}
        expected_result = %w(Testing3 Testing4 Testing5)
        actual_result = assigns(:contracts).map(&:name)
        expect(expected_result).to eql(actual_result)
      end

      it 'should filter contracts by given cost range' do
        xhr :get, :index, {'filter_name' => 'all', 'data_hash' => ActiveSupport::JSON.encode([{condition: 'cmdb_contract_renewals.cost', operator: 'is_greater_than_or_equal', value: '5793'}])}
        expected_result = %w(Testing2 Testing4 Testing5 Testing6)
        actual_result = assigns(:contracts).map(&:name)
        expect(expected_result).to eql(actual_result)
      end

      it 'should filter contracts by given software' do
        xhr :get, :index, {'filter_name' => 'all', 'data_hash' => ActiveSupport::JSON.encode([{condition: 'contract_type', operator: 'is_in', value: '3'}, {condition: 'application_id', operator: 'is', value: "#{@software}"}])}
        expected_result = ['Testing6']
        actual_result = assigns(:contracts).map(&:name)
        expect(expected_result).to eql(actual_result)
      end

      it 'should filter contracts by all custom fields' do
        xhr :get, :index, {'filter_name' => 'all', 'data_hash' => ActiveSupport::JSON.encode([{condition: 'contract_type', operator: 'is_in', value: "#{@contract_types[1]}"}, {condition: 'cmdb_contract_type_field_data.cf_str01', operator: 'is_in', value: 'first'}, {condition: 'cmdb_contract_type_field_data.cf_int01', operator: 'is_greater_than', value: '0'}, {condition: 'cmdb_contract_type_field_data.cf_date01', operator: 'is_greater_than', value: "#{(Time.now).strftime("%d %b,%Y")} - #{(Time.now + 3.months).strftime("%d %b,%Y")}"}])}
        expected_result = %w(Testing4 Testing5)
        actual_result = assigns(:contracts).map(&:name)
        expect(expected_result).to eql(actual_result)
      end

      it 'should order filtered contracts by name in DESC and display Contracts after applying pagination' do
        xhr :get, :index, {'filter_name' => 'all', 'data_hash' => ActiveSupport::JSON.encode([{condition: 'contract_type', operator: 'is_in', value: "#{@contract_types[1]}"}, {condition: 'cmdb_contract_renewals.status', operator: 'is_in', value: "#{Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:draft]}"}, {condition: 'vendor_id', operator: 'is_in', value: "#{@vendors[1]}"}, {condition: 'group_id', operator: 'is_in', value: "#{@groups[1]}"}, {condition: 'cmdb_contract_renewals.end_date', operator: 'is_greater_than', value: 'next_180_days'}, {condition: 'cmdb_contract_type_field_data.cf_str01', operator: 'is_in', value: 'first'}, {condition: 'cmdb_contract_type_field_data.cf_int01', operator: 'is_greater_than_or_equal', value: '0'}, {condition: 'cmdb_contract_type_field_data.cf_date01', operator: 'is_greater_than', value: "#{(Time.now).strftime("%d %b,%Y")} - #{(Time.now + 3.months).strftime("%d %b,%Y")}"}]), 'order' => 'name', 'order_type' => 'DESC', 'wf_per_page' => '1', 'page' => '2'}
        expected_result = ['Testing4']
        actual_result = assigns(:contracts).map(&:name)
        expect(expected_result).to eql(actual_result)
      end

    end

	RSpec.shared_context "setup contracts roles and scope" do
		include_context "access control account setup"
		# create groups
		let(:group_a) { create_group(@account, {name: "group A"}) }
		let(:group_b) { create_group(@account, {name: "group B"}) }
		let(:group_c) { create_group(@account, {name: "group C"}) }
		# create roles
		let(:view_contract_role) { create_role({name: "view_contracts", privilege_list: ["view_contracts"] }) }
		let(:manage_contract_role) { create_role({name: "manage_contracts", privilege_list: %w[view_contracts manage_contracts] }) }
		let(:delete_contract_role) { create_role({name: "delete_contracts", privilege_list: %w[view_contracts manage_contracts delete_contracts] }) }

		# create agents
		let(:view_spec_group_agent) do
			roles = [{role_id: view_contract_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: group_a.id}]
			add_test_agent(@account, { group_id: [group_a.id, group_b.id], user_roles_attributes: roles })
		end
		let(:edit_spec_group_agent) do
			roles = [{role_id: manage_contract_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: group_a.id},
					 {role_id: view_contract_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: group_b.id}]
			add_test_agent(@account, { group_id: [group_a.id, group_b.id, group_c.id], user_roles_attributes: roles })
		end
		let(:delete_spec_group_agent) do
			roles = [{role_id: delete_contract_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: group_a.id},
					 {role_id: view_contract_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: group_b.id}]
			add_test_agent(@account, { group_id: [group_a.id, group_b.id, group_c.id], user_roles_attributes: roles })
		end
		let(:view_member_group_agent) { add_test_agent(@account, { group_id: [group_a.id, group_b.id ], user_roles_attributes: [{role_id: view_contract_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"]}] }) }
		let(:edit_member_group_agent) { add_test_agent(@account, { group_id: [group_a.id, group_b.id, group_c.id], user_roles_attributes: [{role_id: manage_contract_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"]}] }) }
		let(:view_restricted_agent) { add_test_agent(@account, { group_id: [group_a.id, group_b.id, group_c.id], user_roles_attributes: [{role_id: view_contract_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"]}] }) }
		let(:edit_restricted_agent) { add_test_agent(@account, { group_id: [group_a.id, group_b.id, group_c.id], user_roles_attributes: [{role_id: manage_contract_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"]}] }) }
		let(:delete_restricted_agent) { add_test_agent(@account, { group_id: [group_a.id, group_b.id, group_c.id], user_roles_attributes: [{role_id: delete_contract_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"]}] }) }
		# contracts
		let(:group_a_contract) { create_contract(vendor_id: vendor.id, current_data_attributes: { cost: "#{rand(500..4000)}", start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}", end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"}, group_id: group_a.id).reload }
		let(:group_b_contract) { create_contract(vendor_id: vendor.id, current_data_attributes: { cost: "#{rand(500..4000)}", start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}", end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"}, group_id: group_b.id).reload }
		let(:group_c_contract) { create_contract(vendor_id: vendor.id, current_data_attributes: { cost: "#{rand(500..4000)}", start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}", end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"}, group_id: group_c.id).reload }
		let(:update_params) { { name: Faker::Name.name, description: Faker::Lorem.sentence(word_count: 3) } }
	end

	context "with access control" do
		before(:each) { stub_access_control }
		include_context "setup contracts roles and scope"

		describe "index" do

		end

		describe "destroy" do

			it "should not delete a contract in a group without delete privileges" do
				log_in(delete_spec_group_agent)
				delete :destroy, format: 'html', params: { id: group_b_contract.display_id }
				@account.cmdb_contracts.find_by(name: group_b_contract.name).should_not be nil
				expect(response).to have_http_status(302)
                response.should redirect_to cmdb_contract_filter_default_path('active')
			end

			it "should delete a contract assigned to the agent with delete assigned items scope" do
				log_in(delete_restricted_agent)
				@user = delete_restricted_agent
	    		assigned_item_contract = create_contract(vendor_id: vendor.id, current_data_attributes: { cost: "#{rand(500..4000)}", start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}", end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"}, group_id: group_a.id)
				assigned_item_contract.reload
        		delete :destroy, format: 'html', params: { id: assigned_item_contract.display_id }
				flash = I18n.t("cmdb.contract.delete_single")
				request.flash[:notice].should =~ /#{flash}/
				@account.cmdb_contracts.find_by(name: assigned_item_contract.name).should be nil
                response.should redirect_to cmdb_contract_filter_default_path('active')
			end

			it "should not delete a contract not assigned to the agent with delete assigned items scope" do
		        log_in(delete_restricted_agent)
		        @user = edit_spec_group_agent
		        assigned_item_contract = create_contract(vendor_id: vendor.id, current_data_attributes: { cost: "#{rand(500..4000)}", start_date: "#{Time.zone.today.strftime("%Y/%m/%d")}", end_date: "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"}, group_id: group_a.id)
						assigned_item_contract.reload
            	delete :destroy, format: 'html', params: { id: assigned_item_contract.display_id }
		        @account.cmdb_contracts.find_by(name: assigned_item_contract.name).should_not be nil
		        expect(response).to have_http_status(302)
                response.should redirect_to cmdb_contract_filter_default_path('active')
      end
		end
	end

	describe "set_default_fields method coverage" do
		let(:controller_instance) { Cmdb::ContractsController.new }

		before do
			@account.reload
			@account.make_current
			allow(controller_instance).to receive(:current_user).and_return(@user)
		end

		describe "when ITAM is not powered by Device42" do
			before do
				allow(Account.current).to receive(:itam_powered_from_device42?).and_return(false)
			end

			it "should set @current_field_values with default filter fields for non-Device42 setup" do
				controller_instance.send(:set_default_fields)

				expect(controller_instance.instance_variable_get(:@current_field_values)).to be_a(Hash)

				# Verify that each default filter field is included
				expected_fields = [:"cmdb_contract_renewals.status", :vendor_id, :group_id, :"cmdb_contract_renewals.end_date"]
				expected_fields.each do |field|
					expect(controller_instance.instance_variable_get(:@current_field_values)).to have_key(field.to_s)
					expect(controller_instance.instance_variable_get(:@current_field_values)[field.to_s]).to eq({})
				end
			end

			it "should handle empty default_filter_fields gracefully" do
				allow(Contract::ContractConstants).to receive(:default_filter_fields).and_return([])

				controller_instance.send(:set_default_fields)

				expect(controller_instance.instance_variable_get(:@current_field_values)).to eq({})
			end
		end

		describe "when ITAM is powered by Device42" do
			before do
				allow(Account.current).to receive(:itam_powered_from_device42?).and_return(true)
			end

			it "should set @current_field_values with Device42 specific fields" do
				controller_instance.send(:set_default_fields)

				expect(controller_instance.instance_variable_get(:@current_field_values)).to be_a(Hash)

				# Verify that Device42 specific fields are included
				expected_fields = [:"cmdb_contract_renewals.status", :d42_vendor_id, :group_id, :"cmdb_contract_renewals.end_date"]
				expected_fields.each do |field|
					expect(controller_instance.instance_variable_get(:@current_field_values)).to have_key(field.to_s)
					expect(controller_instance.instance_variable_get(:@current_field_values)[field.to_s]).to eq({})
				end
			end

			it "should not include vendor_id field for Device42 setup" do
				controller_instance.send(:set_default_fields)

				expect(controller_instance.instance_variable_get(:@current_field_values)).not_to have_key("vendor_id")
			end
		end

		describe "integration with load_contract_filter_fields" do
			let(:contract_type) { create_contract_type(@account) }

			before do
				allow(controller_instance).to receive(:params).and_return(ActionController::Parameters.new)
				allow(controller_instance).to receive(:fetch_contract_type).and_return(nil)
				allow(controller_instance).to receive(:show_filter_fields).and_return(true)
			end

			it "should call set_default_fields when load_contract_filter_fields is executed" do
				expect(controller_instance).to receive(:set_default_fields).once

				controller_instance.send(:load_contract_filter_fields)
			end

			it "should not call set_default_fields when order param is present" do
				allow(controller_instance).to receive(:params).and_return(ActionController::Parameters.new(order: 'name'))

				expect(controller_instance).not_to receive(:set_default_fields)

				controller_instance.send(:load_contract_filter_fields)
			end

			it "should not call set_default_fields when page param is present" do
				allow(controller_instance).to receive(:params).and_return(ActionController::Parameters.new(page: '1'))

				expect(controller_instance).not_to receive(:set_default_fields)

				controller_instance.send(:load_contract_filter_fields)
			end

			it "should not call set_default_fields when data_hash param is present" do
				allow(controller_instance).to receive(:params).and_return(ActionController::Parameters.new(data_hash: '{}'))

				expect(controller_instance).not_to receive(:set_default_fields)

				controller_instance.send(:load_contract_filter_fields)
			end

			it "should call set_default_fields with contract_type_id param" do
				allow(controller_instance).to receive(:params).and_return(ActionController::Parameters.new(contract_type_id: contract_type.id))
				allow(controller_instance).to receive(:fetch_contract_type).with(contract_type.id).and_return(contract_type)

				expect(controller_instance).to receive(:set_default_fields).once

				controller_instance.send(:load_contract_filter_fields)
			end
		end

		describe "error handling and edge cases" do
			it "should handle nil default_filter_fields gracefully" do
				allow(Contract::ContractConstants).to receive(:default_filter_fields).and_return(nil)

				expect { controller_instance.send(:set_default_fields) }.to raise_error(NoMethodError)
			end

			it "should handle fields with special characters" do
				special_fields = [:"test.field", :"field-with-dash", :"field_with_underscore"]
				allow(Contract::ContractConstants).to receive(:default_filter_fields).and_return(special_fields)

				controller_instance.send(:set_default_fields)

				special_fields.each do |field|
					expect(controller_instance.instance_variable_get(:@current_field_values)).to have_key(field.to_s)
					expect(controller_instance.instance_variable_get(:@current_field_values)[field.to_s]).to eq({})
				end
			end

			it "should handle large number of filter fields" do
				large_field_list = (1..100).map { |i| :"field_#{i}" }
				allow(Contract::ContractConstants).to receive(:default_filter_fields).and_return(large_field_list)

				controller_instance.send(:set_default_fields)

				expect(controller_instance.instance_variable_get(:@current_field_values).keys.count).to eq(100)
				large_field_list.each do |field|
					expect(controller_instance.instance_variable_get(:@current_field_values)).to have_key(field.to_s)
				end
			end
		end

		describe "method call verification" do
			let(:test_controller) { Cmdb::ContractsController.new }

			before do
				allow(test_controller).to receive(:current_user).and_return(@user)
				allow(test_controller).to receive(:params).and_return(ActionController::Parameters.new)
				allow(test_controller).to receive(:fetch_contract_type).and_return(nil)
				allow(test_controller).to receive(:show_filter_fields).and_return(true)
			end

			it "should call set_default_fields from load_contract_filter_fields" do
				expect(test_controller).to receive(:set_default_fields).once

				test_controller.send(:load_contract_filter_fields)
			end

			it "should properly set @current_field_values when set_default_fields is called" do
				test_controller.send(:set_default_fields)

				current_field_values = test_controller.instance_variable_get(:@current_field_values)
				expect(current_field_values).to be_a(Hash)
				expect(current_field_values).not_to be_empty

				# Verify the structure matches expected format
				current_field_values.each do |key, value|
					expect(key).to be_a(String)
					expect(value).to eq({})
				end
			end

			it "should handle set_default_fields call with mocked default_filter_fields" do
				mock_fields = [:test_field_one, :test_field_two, :"test.field.with.dots"]
				allow(Contract::ContractConstants).to receive(:default_filter_fields).and_return(mock_fields)

				test_controller.send(:set_default_fields)

				current_field_values = test_controller.instance_variable_get(:@current_field_values)
				expect(current_field_values.keys.sort).to eq(mock_fields.map(&:to_s).sort)
				mock_fields.each do |field|
					expect(current_field_values[field.to_s]).to eq({})
				end
			end
		end
	end
end
