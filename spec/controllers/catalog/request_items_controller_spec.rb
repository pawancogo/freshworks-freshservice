require 'spec_helper'

describe Catalog::RequestItemsController do
	include TicketHelper
	include RolesHelper
	include Itil::RequesterGroupHelper
	include GroupHelper
	include MobileHelper
	include APIAuthHelper
	include Cmdb::CmdbTestHelper
	include Cmdb::ProductHelper
	include Catalog::ItemHelper
	include AttachmentHelper
	include WorkspaceHelper

	setup :activate_authlogic

	before_all do
	  @category = create_service_category
	  @group = @account.groups.first
	  @user = add_new_user(@account)
	  @group_role = create_ticket_group_role
		group_role_arr = [{ role_id: @group_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
    @group_agent = add_test_agent(@account, {user_roles_attributes: group_role_arr, group_id: @group.id})
	  @restricted_role = create_ticket_restricted_role
    @restricted_agent = add_test_agent(@account, {role: @restricted_role.id})
	  @requester_group = create_requester_group(@account)
	  @requester_group_user = add_new_user(@account, requester_group_ids: [@requester_group.id])
	  @requester_group_item = create_service_item(@category.id, group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level], requester_group_visibilities: {group_id: @requester_group.id})
	end

	before(:each) do
		allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
		login_admin
	end

	let(:item) { create_service_item(@category.id) }

	let(:service_request) { create_service_request }

	it_should_behave_like :ItemMethods

	describe "#fetch_requested_items" do 

		it "should fetch requested items" do
			req_item = create_catalog_requested_item(service_request.id, item.id, 1)
			get :fetch_requested_item, :format => 'html', params: { :requested_item_id => "#{req_item.id}", 
				:service_request_id => "#{service_request.id}", :id => "#{service_request.display_id}" }
			expect(response).to be_successful
			response.should render_template "catalog/shared/_requested_item_edit_form"
			response.body.should =~ /service_request_id=#{service_request.id}/
		end

		it "should fetch requested items with bo" do
		  item = create_service_item_with_lookup_fields(@category.id, {with_conditions: true})
		  req_item = create_catalog_requested_item(service_request.id, item.id, 1)
		  get :fetch_requested_item, format: 'html', params: { requested_item_id: "#{req_item.id}",
				service_request_id: "#{service_request.id}", id: "#{service_request.display_id}" }
		  expect(response).to be_successful
		  response.should render_template 'catalog/shared/_requested_item_edit_form'
		  response.body.should =~ /service_request_id=#{service_request.id}/
		end

		it "should fetch requested items with bo hash conditions" do
		  item = create_service_item_with_lookup_fields_condition_hash(@category.id, {with_conditions: true})
		  req_item = create_catalog_requested_item(service_request.id, item.id, 1)
		  get :fetch_requested_item, format: 'html', params: { requested_item_id: "#{req_item.id}",
				service_request_id: "#{service_request.id}", id: "#{service_request.display_id}" }
		  expect(response).to be_successful
		  response.should render_template 'catalog/shared/_requested_item_edit_form'
		  response.body.should =~ /service_request_id=#{service_request.id}/
		end

	end

	describe "#update_requested_item" do

		it "should update requested item" do
			req_item = requested_item_value(item, service_request)
			update_field = item.fields.first
			put :update_requested_item, params: { :catalog_requested_item => { :stage => "1", :requested_item_value_attributes => { update_field.name => "Changed Text" } },
				:commit => "Update", :_ => "", :requested_item_id => "#{req_item.id}", 
				:service_request_id => "#{service_request.id}", :id => "#{service_request.display_id}" }
			expect(response).to be_successful
			@account.catalog_items.find(item.id).requested_items.find(req_item.id).requested_item_values[update_field.label].should == "Changed Text"
			response.should render_template "catalog/request_items/_item_info"
		end

		it "should not update the requested item if not allowed to update" do
			req_item = requested_item_value(item, service_request)
			item.update(:deleted => true)
			update_field = item.fields.first
			put :update_requested_item, params: { :catalog_requested_item => { :requested_item_value_attributes => { update_field.name => "Changed Text" } },
				:commit => "Update", :_ => "", :requested_item_id => "#{req_item.id}", 
				:service_request_id => "#{service_request.id}", :id => "#{service_request.display_id}" }
			item.update(:deleted => false)
			response.should render_template(:partial => "catalog/request_items/_item_info")
			@account.catalog_items.find(item.id).requested_items.find(req_item.id).requested_item_values[update_field.label].should == "Existing Text"
    end

		it "should not be allowed to update additional items when business rules configured" do
			@account.features.business_rules.create
			allow_any_instance_of(Account).to receive(:br_system_action_enabled?).and_return(true)
			rule1_data = {"action_data": {"action": [{"name": ["edit_service_item"], "property": "disable"}]}, "condition_data": {"all": nil}}
			business_rule1 = FactoryBot.build(:business_rule, rule_data: rule1_data, flags: 13, rule_type:3)
			business_rule1.save(validate: false)

			req_item = requested_item_value(item, service_request)
			update_field = item.fields.first
			put :update_requested_item, params: { catalog_requested_item: { stage: "1", requested_item_value_attributes: { update_field.name => "Changed Text" } },
					commit: "Update", _: "", requested_item_id: "#{req_item.id}",
					service_request_id: "#{service_request.id}", id: "#{service_request.display_id}" }
			@account.business_rules.destroy_all
      response.should render_template(partial: "catalog/request_items/_item_info")
			@account.catalog_items.find(item.id).requested_items.find(req_item.id).requested_item_values[update_field.label].should == "Existing Text"
		end

		it 'should update the requested item if allowed to update' do
      lookup_item = create_service_item_with_bo_lookup_fields(@category.id)
      req_item = requested_item_value(lookup_item, service_request)
      update_field = lookup_item.fields.first
      put :update_requested_item, params: { catalog_requested_item: { requested_item_value_attributes: { update_field.name => 12 } },
        commit: 'Update', _: '', requested_item_id: "#{req_item.id}",
        service_request_id: "#{service_request.id}", id: "#{service_request.display_id}" }
      response.should be_successful
      lookup_item.destroy
    end

		it 'should show error if update failed' do
			req_item = requested_item_value(item, service_request)
			update_field = item.fields.first
			allow_any_instance_of(Catalog::RequestedItem).to receive(:update).and_return(false)
			put :update_requested_item, params: { catalog_requested_item: { requested_item_value_attributes: { update_field.name => Faker::Lorem.characters(number: 5) } },
				commit: 'Update', _: '', requested_item_id: req_item.id, service_request_id: service_request.id, id: service_request.display_id }
			response.should render_template(partial: 'catalog/request_items/_item_info')
			response.body.to_s =~ /is available for this time period/
		end

		it "should request item with dynamic section" do 
	    	item = create_service_item_with_dynamic_section(@category.id)
	    	req_data = get_ds_req_item_data(item.fields.first)
	    	post :purchase_order, :format => 'html', params: { "requested_for"=>Faker::Internet.email,
						 :requested_item_values => {"#{item.display_id}"=>{"item_id" => item.id.to_s, "requested_item_value_attributes" => req_data }}, :id => item.display_id.to_s }
			req_data.each do |k,v|
				value = v.in?(["true","false"]) ? v.to_bool : v
				assigns[:service_request].requested_catalog_items.first.send(k).should eql(value)
			end
			if controller.class.to_s == "Catalog::RequestItemsController"
				response.should redirect_to helpdesk_ticket_path(assigns[:service_request])
			else
				response.should redirect_to support_ticket_path(assigns[:service_request])
			end
    	end

	end

	describe "#detach_requested_item" do

		it "should detach a requested item" do
			sec_item = create_service_item(@category.id)
			label = Faker::Lorem.characters(number: 30)
			req_item = create_catalog_requested_item(service_request.id, item.id, 1)
			req_item = create_catalog_requested_item(service_request.id, sec_item.id, 0)
			delete :detach_requested_item, :format => 'json', params: { :service_request_id => "#{service_request.id}", :id => "#{req_item.id}" }
			expect(response).to be_successful
			response.body.should =~ /true/
		end

	end

	describe "#index" do

		it "should load the Index page" do
			get :index, :format => 'html'
			expect(response).to be_successful
			response.should render_template "catalog/request_items/index"
			response.body.should =~ /New Service Request/
		end	

		it 'should go to the ember index page by default' do
			request.cookies["_itildesk_session"] = true # added this to mock as web request
			get 'index'
			response.body.should =~ %r{\/a\/catalog\/request-items\">redirected}
		end
	end

	describe "#show" do

		it "should go to the Show page" do
			get :show, :format => 'html', params: { :id => item.display_id }
			expect(response).to be_successful
			response.should render_template "catalog/request_items/show"
			response.body.should =~ /Place Request/
		end

		it "should go to the Show page with additional items" do
			item = create_service_item_with_n_additional_items(category_id: @category.id, child_count: 60)
			get :show, format: 'html', params: { id: item.display_id }
			expect(response).to be_successful
			response.should render_template "catalog/request_items/show"
			response.body.should =~ /Place Request/
		end

		it "should go to the ember ticket show page if ember feature is enabled and current agent prefers it (toggle)" do
			redirect_item = create_service_item(@category.id)
			request.cookies["_itildesk_session"] = true # added this to mock as web request
			get :show, params: { id: redirect_item.display_id }
			response.body.should =~ %r{a/catalog/request-items/#{redirect_item.display_id}\">redirected}
		end

		it "should go to the ember ticket show page if ember feature is enabled (without toggle)" do
			redirect_item = create_service_item(@category.id)
			request.cookies["_itildesk_session"] = true # added this to mock as web request
			get :show, params: { id: redirect_item.display_id }
			response.body.should =~ %r{a/catalog/request-items/#{redirect_item.display_id}\">redirected}
		end

		it "should go to the Show page if ember feature is enabled and view is sidepanel" do
			get :show, format: 'html', params: { id: item.display_id }
			response.should be_successful
			response.should render_template "catalog/request_items/show"
			response.body.should =~ /Place Request/
		end
	end

	describe "#add_additional_items" do

		context 'when requested user id passed' do
			it 'create the service request for user' do
				@account.priority_matrix.update(enabled: true)
				post :purchase_order, format: 'html', params: { requested_for: '', requested_for_id: @account.users.first.id, is_parent: '',
				requested_item_values: { "#{item.display_id}": { item_id: "#{item.id}", requested_item_value_attributes: {  } }}, id: "#{item.display_id}" }
				path = request[:controller].eql?('support/catalog/items') ? support_ticket_path(assigns[:service_request]) : helpdesk_ticket_path(assigns[:service_request])
				response.should redirect_to path
			end
		end

		it "should add additional items" do
			sec_item = create_service_item(@category.id)
			req_item = create_catalog_requested_item(service_request.id, item.id, 1)
			post :add_additional_items, :format => 'html', params: { :requested_for => service_request.requester.email, :requested_for_id => "", :is_parent => "false", 
			:requested_item_values => { "#{sec_item.id}" => { :item_id => "#{sec_item.id}", :requested_item_value_attributes => {  } }}, :service_request_id => service_request.id }
			expect(response).to be_successful
			response.body.should =~ /#{sec_item.name}/
			response.should render_template("catalog/request_items/_request_item")
    end

		it "should not be allowed to add additional items when business rules configured" do
			@account.features.business_rules.create
			allow_any_instance_of(Account).to receive(:br_system_action_enabled?).and_return(true)
			rule1_data = {"action_data": {"action": [{"name": ["add_service_item"], "property": "disable"}]}, "condition_data": {"all": nil}}
			business_rule1 = FactoryBot.build(:business_rule, rule_data: rule1_data, flags: 13, rule_type:3)
			business_rule1.save(validate: false)
			post :add_additional_items, format: 'html', params: { requested_for: service_request.requester.email, requested_for_id: "", is_parent: "false",
					 requested_item_values: { "#{@requester_group_item.id}":  { item_id: "#{@requester_group_item.id}", requested_item_value_attributes: {  } }},
					 service_request_id: "#{service_request.id}", id: "#{service_request.display_id}" }

			result = parse_json(response)
			expect(result["req_item_errors"]).to eq "Business rules Business Rules Violated - service item can't be added"
			@account.business_rules.destroy_all
		end

		it "should add loaner item to the SR" do
			sr = create_service_request
			loaner_item = create_service_item(@category.id, {:item_type => 2})
			default_format = Account.current.date_type(:default_system_format)

			post :add_additional_items, :format => 'html', params: { :requested_for => service_request.requester.email, :requested_for_id => "", :is_parent => "true", 
			:requested_item_values => { "#{loaner_item.id}" => { :item_id => "#{loaner_item.id}",  "item_type"=>"2",:from_date_date => 1.day.since(Time.now).strftime(default_format),:from_date_time => "9:00am",
					:to_date_date => 1.day.since(Time.now).strftime(default_format),:to_date_time =>"10:00am", :requested_item_value_attributes => {  } }}, :service_request_id => service_request.id }

			expect(response).to be_successful
			response.body.should =~ /#{loaner_item.name}/
			response.should render_template("catalog/request_items/_request_item")
		end

		it "renders empty when save fails" do
			sec_item = create_service_item(@category.id)
			req_item = create_catalog_requested_item(service_request.id, item.id, 1)
			allow_any_instance_of(Catalog::RequestedItem).to receive(:save).and_return(false)
			post :add_additional_items, :format => 'html', params: { :requested_for => service_request.requester.email, :requested_for_id => "", :is_parent => "false", 
			:requested_item_values => { "#{sec_item.id}" => { :item_id => "#{sec_item.id}", :requested_item_value_attributes => {  } }}, :service_request_id => service_request.id }
			expect(response.body).to be_empty
		end

		it 'Should create SR with custom multiselect dropdown field with additional_items containing ms fields', :sidekiq_testing_inline do
    		item = create_multi_select_bundle_item(@category.id)
    		SidekiqWorker.enqueue(CatalogItemFormserv, { item_id: item.id, to_db: true })
    		ms_dropdown_choices = item.multi_select_dropdown_fields.first.choices.map(&:id)
    		ms_values =  item.multi_select_dropdown_fields.first.choices.map(&:value)
    		field_data = { item.fields.first.name => ms_dropdown_choices }
    		post :purchase_order, format: 'html', params: { 'requested_for' => Faker::Internet.email,
           		:requested_item_values => { "#{item.display_id}" => { 'item_id' => item.id.to_s, 'requested_item_value_attributes' => field_data } }, id: item.display_id.to_s }
        	expect(response).to have_http_status(302)
        	expect(assigns[:service_request].requested_catalog_items.first.msf_data(item.multi_select_dropdown_fields.first, :value)).to eq(ms_values)
        	expect(assigns[:service_request].requested_catalog_items.first.msf_data(item.additional_items[0].multi_select_fields.first, :value)).to eq(ms_values)
    	end

	end

	describe "#loaner items" do 
		before_all do
			@config_item = create_config_item({:ci_type_id => @account.ci_types.hardware,:usage_type => 2})
			ci_type_id = @config_item.ci_type.id
			product_id = @config_item.send(@config_item.indexed_fields_hash[:default_product])
			@loaner_item = create_service_item(@category.id, {:item_type => 2,:ci_type_id => ci_type_id,:product_id => product_id})
		end

		it "should create a loaner service request for item with asset type and product" do
			default_format = Account.current.date_type(:default_system_format)
			post :purchase_order, :format => 'html', params: { "requested_for"=>Faker::Internet.email, 
					:requested_item_values => {"#{@loaner_item.display_id}"=>{"item_id"=>@loaner_item.id,:from_date_date => 1.day.since(Time.now).strftime(default_format),:from_date_time => "9:00am",
					:to_date_date => 1.day.since(Time.now).strftime(default_format),:to_date_time =>"10:00am"}}, :id => @loaner_item.display_id }
			response.should redirect_to helpdesk_ticket_path(assigns[:service_request])
		end

		it "should create a loaner service request for item with asset type and product for another slot" do
			default_format = Account.current.date_type(:default_system_format)
			post :purchase_order, :format => 'html', params: { "requested_for"=>Faker::Internet.email, 
					:requested_item_values => {"#{@loaner_item.display_id}"=>{"item_id"=>@loaner_item.id,:from_date_date => 1.day.since(Time.now).strftime(default_format),:from_date_time => "10:00am",
					:to_date_date => 1.day.since(Time.now).strftime(default_format),:to_date_time =>"11:00am"}}, :id => @loaner_item.display_id }
			response.should redirect_to helpdesk_ticket_path(assigns[:service_request])
		end

		it "should create a loaner service request for item without asset type and product" do
			loaner_item = create_service_item(@category.id, {:item_type => 2})
			default_format = Account.current.date_type(:default_system_format)
			post :purchase_order, :format => 'html', params: { "requested_for"=>Faker::Internet.email, 
					:requested_item_values => {"#{loaner_item.display_id}"=>{"item_id"=>loaner_item.id,:from_date_date => 1.day.since(Time.now).strftime(default_format),:from_date_time => "9:00am",
					:to_date_date => 1.day.since(Time.now).strftime(default_format),:to_date_time =>"10:00am"}}, :id => loaner_item.display_id }
			response.should redirect_to helpdesk_ticket_path(assigns[:service_request])
		end

	end

	describe "#software request items" do

		it "should create a software service request for sw item with app given" do
      app = Cmdb::Application.create(name: "Sample_app_+#{Time.now.to_i}", status_id: Cmdb::Application::STATUS_CODES.key(:managed))
			sw_item_with_app = create_service_item(@category.id, {item_type: 101, product_id: app.id})
			existing_req_item_count = sw_item_with_app.requested_items.count
			post :purchase_order, :format => 'html', params: { "requested_for" => Faker::Internet.email,
					:requested_item_values => {"#{sw_item_with_app.display_id}" => {"item_id" => sw_item_with_app.id}}, id: sw_item_with_app.display_id }
			response.should redirect_to helpdesk_ticket_path(assigns[:service_request])
			sw_item_with_app.requested_items.count.should eql existing_req_item_count + 1
      sw_item_with_app.destroy
		end

		it "should create a software service request for sw item with no app given" do
			sw_item_without_app = create_service_item(@category.id, {item_type: 101})
			existing_req_item_count = sw_item_without_app.requested_items.count
			post :purchase_order, format: 'html', params: { "requested_for" => Faker::Internet.email,
					requested_item_values: {"#{sw_item_without_app.display_id}" => {"item_id" => sw_item_without_app.id}}, id: sw_item_without_app.display_id }
			response.should redirect_to helpdesk_ticket_path(assigns[:service_request])
			sw_item_without_app.requested_items.count.should eql existing_req_item_count + 1
      sw_item_without_app.destroy
		end

	end

	describe "#request New item" do

		it "should not create a loaner request with no from and to date " do
			loaner_item = create_service_item(@category.id, {:item_type => 2})
			post :purchase_order, :format => 'html', params: { "requested_for"=>Faker::Internet.email, 
					:requested_item_values => {"#{loaner_item.display_id}"=>{"item_id"=>loaner_item.id}}, :id => loaner_item.display_id }
			msg = assigns[:service_request].requested_catalog_items.first.errors.first.message.to_s
			request.flash[:error].should =~ /#{msg}/
		end

		it "should request item with additional items as requested items" do
			item = create_service_item_with_additional_items(@category.id)
			first_additional_item = item.item_mappings.first
			construct_ri_values = item.additional_items.inject({}) {|hsh, item|
						hsh["#{item.display_id}"] = {:selected => (item.id == first_additional_item.additional_item_id),
							:item_id => item.id, :quantity => 2, 
							:requested_item_value_attributes => {}}
						hsh
					}
			post :purchase_order, :format => 'html', params: { "requested_for"=>Faker::Internet.email, 
					:requested_item_values => {"#{item.display_id}"=>{"item_id"=>item.id}}.merge(construct_ri_values), :id => item.display_id }
			
			(assigns[:service_request].requested_catalog_items.map(&:item_id).include? first_additional_item.additional_item_id).should be_truthy
			response.should redirect_to helpdesk_ticket_path(assigns[:service_request])
		end

		it "should request item with additional items with create child sr" do
			item = create_service_item_with_additional_items(@category.id, true)
			first_additional_item = item.item_mappings.first
			construct_ri_values = item.additional_items.each_with_object({}) do |item, hsh|
				hsh["#{item.display_id}"] = { selected: (item.id == first_additional_item.additional_item_id),
					item_id: item.id, quantity: 2, requested_item_value_attributes: {}}
			end
			post :purchase_order, format: 'html', params: { "requested_for" => Faker::Internet.email,
					requested_item_values: { "#{item.display_id}" => { "item_id" => item.id }}.merge(construct_ri_values), id: item.display_id }
			(assigns[:service_request].requested_catalog_items.size.eql?(1)).should be_truthy
			response.should redirect_to helpdesk_ticket_path(assigns[:service_request])
		end

    it 'should create a SR when logged in agent and create a SR for requester who doesnt have group visibility to the item' do
      item = create_service_item(@category.id, group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level], requester_group_visibilities: {group_id: @requester_group.id, })
      post :purchase_order, format: 'html', params: { requester_email: @user.email, requested_for: @user.email, requested_item_values: { item.display_id.to_s => { "item_id": item.id } }, id: item.display_id }
      expect(assigns[:service_request].requested_catalog_items.map(&:item_id)).to include(item.id)
    end

		it "should request item with additional items as child ticket" do
			## Need to rewrite to sidekiq inline
			item = create_service_item_with_additional_items(@category.id, true)
			first_additional_item = item.item_mappings.first
			construct_ri_values = item.additional_items.inject({}) {|hsh, item|
						hsh["#{item.display_id}"] = {:selected => (item.id == first_additional_item.additional_item_id),
							:item_id => item.id, :quantity => 2, 
							:requested_item_value_attributes => {}}
						hsh
					}
			Itil::CreateChildTickets.jobs.clear
			Sidekiq::Testing.fake! do
				post :purchase_order, :format => 'html', params: { "requested_for" => Faker::Internet.email,
						:requested_item_values => {"#{item.display_id}" => {"item_id" => item.id}}.merge(construct_ri_values), :id => item.display_id }
				expect(Itil::CreateChildTickets.jobs.size).to equal(1)
				response.should redirect_to helpdesk_ticket_path(assigns[:service_request])
      end
		end

		it "should request item with additional items as child ticket without attachments - no attachment config" do
			allow_any_instance_of(Account).to receive(:itsm_sr_item_attachment?).and_return(true)
			attachment = build_attachment
			item = create_service_item(@category.id)
			requested_params = { "#{item.display_id}" => { item_id: item.id, selected: true }}
			Sidekiq::Testing.inline! do
				Itil::CreateChildTickets.perform_async({ account_id: @account.id,
                                                     parent_id: service_request.display_id,
                                                     current_user_id: @user.id,
                                                     requested_item_values: requested_params,
                                                     attachments: { item.display_id => [attachment.id] },
                                                     cloud_attachments: { item.display_id => [] }})
			end
			service_request.reload
			expect(service_request.minor_tickets.first.requested_catalog_items.size).to be_present
			expect(service_request.minor_tickets.first.requested_catalog_items.first.default_attachments).to be_empty
		end

		it "should request item with additional items as child ticket without attachments - flag disabled" do
			attachment = build_attachment
			item = create_service_item(@category.id, { attachment_visibility: true })
			requested_params = { "#{item.display_id}" => { item_id: item.id, selected: true }}
			Sidekiq::Testing.inline! do
				Itil::CreateChildTickets.perform_async({ account_id: @account.id,
                                                     parent_id: service_request.display_id,
                                                     current_user_id: @user.id,
                                                     requested_item_values: requested_params,
                                                     attachments: { item.display_id => [attachment.id] },
                                                     cloud_attachments: { item.display_id => [] }})
			end
			service_request.reload
			expect(service_request.minor_tickets.first.requested_catalog_items.size).to be_present
			expect(service_request.minor_tickets.first.requested_catalog_items.first.default_attachments).to be_empty
		end

		it "should request item with additional items as child ticket with normal attachments - private api" do
			allow_any_instance_of(Account).to receive(:itsm_sr_item_attachment?).and_return(true)
			attachment = build_attachment
			item = create_service_item(@category.id, { attachment_visibility: true })
			requested_params = { "#{item.display_id}" => { item_id: item.id, selected: true }}
			Sidekiq::Testing.inline! do
				Itil::CreateChildTickets.perform_async({ account_id: @account.id,
                                                     parent_id: service_request.display_id,
                                                     current_user_id: @user.id,
                                                     requested_item_values: requested_params,
                                                     attachments: { item.display_id => [attachment.id] },
                                                     cloud_attachments: { item.display_id => [] } })
			end
			service_request.reload
			expect(service_request.minor_tickets.first.requested_catalog_items.size).to be_present
			expect(service_request.minor_tickets.first.requested_catalog_items.first.default_attachments).to be_present
		end

		it "should request item with additional items as child ticket with cloud attachments - private api" do
			allow_any_instance_of(Account).to receive(:itsm_sr_item_attachment?).and_return(true)
			item = create_service_item(@category.id, { attachment_visibility: true })
			requested_params = { "#{item.display_id}" => { item_id: item.id, selected: true }}
			Sidekiq::Testing.inline! do
				Itil::CreateChildTickets.perform_async({ account_id: @account.id,
                                                     parent_id: service_request.display_id,
                                                     current_user_id: @user.id,
                                                     requested_item_values: requested_params,
                                                     attachments: { item.display_id => [] },
                                                     cloud_attachments: { item.display_id => [{ name: 'test1.jpg', attachment_url: 'https://drive.google.com/file/d/test1.jpg', provider: 'google_drive' }]}})
			end
			service_request.reload
			expect(service_request.minor_tickets.first.requested_catalog_items.size).to be_present
			expect(service_request.minor_tickets.first.requested_catalog_items.first.cloud_files).to be_present
		end
	end

	describe "#request new item api" do
		it "should request item with additional items as requested items" do
			item = create_service_item_with_additional_items(@category.id)
			first_additional_item = item.item_mappings.first
			construct_ri_values = item.additional_items.inject({}) {|hsh, item|
						hsh["#{item.display_id}"] = {
							:item_id => (item.id).to_s, :quantity => 2.to_s, 
							:requested_item_value_attributes => {}}
						hsh
					}
			
			post :purchase_order, :format => 'json', params: { "requested_for"=>Faker::Internet.email,
			 			:requested_item_values => {"#{item.display_id}"=>{"item_id"=>item.id.to_s}}.merge(construct_ri_values), :id => item.display_id.to_s }
			(assigns[:service_request].requested_catalog_items.map(&:item_id).include? first_additional_item.additional_item_id).should be_truthy
			result = parse_json(response)
			response.status.should eql(200)
		end

		context 'when item is associated to multiple groups' do
			context 'when user belongs to every group' do
				it 'creates a service request' do
					@requester = create_dummy_customer
					item = create_service_item(@category.id, {:item_type => 1, :visibility => 2, :group_visibility => 2,
							:group_visibilities_attributes => [{group_id: @account.requester_groups.ids.take(2).sort}]})
					@requester.requester_groups = @account.requester_groups
					@requester.save
					post :purchase_order, :format => 'json', params: { "requested_for"=>@requester.email, "requester_email"=>@requester.email,
							:requested_item_values => {"#{item.display_id}"=>{"item_id" => item.id.to_s }}, :id => item.display_id.to_s }
					expect(response).to have_http_status(:ok)
				end
			end
		end

		it "should request item with additional items as child ticket" do
			#need to rewrite to sidekiq inline
			item = create_service_item_with_additional_items(@category.id, true)
			first_additional_item = item.item_mappings.first
			construct_ri_values = item.additional_items.inject({}) {|hsh, item|
						hsh["#{item.display_id}"] = {
							:item_id => item.id.to_s, :quantity => 2.to_s, 
							:requested_item_value_attributes => {}}
						hsh
					}

			Itil::CreateChildTickets.jobs.clear
			Sidekiq::Testing.fake! do
				post :purchase_order, :format => 'json', params: { "requested_for" => Faker::Internet.email,
						:requested_item_values => {"#{item.display_id}" => {"item_id" => item.id.to_s}}.merge(construct_ri_values), :id => item.display_id.to_s }
				expect(Itil::CreateChildTickets.jobs.size).to equal(1)
				response.status.should eql(200)
      end
		end
		it "should not create request item without item details" do
			item = create_service_item_with_additional_items(@category.id)
			first_additional_item = item.item_mappings.first
			post :purchase_order, :format => 'json', params: { "requested_for"=>Faker::Internet.email, 
					:requested_item_values => {}, :id => item.display_id.to_s }
			
			result = parse_json(response)
			expected = result["status"] == false && result["error_code"] == 400
			#expected.should be_truthy
		end
		it "should request item with additional items as requested items with requester_email" do
			item = create_service_item_with_additional_items(@category.id)
			first_additional_item = item.item_mappings.first 
			construct_ri_values = item.additional_items.inject({}) {|hsh, item|
						hsh["#{item.display_id}"] = {
							:item_id => (item.id).to_s, :quantity => 2.to_s, 
							:requested_item_value_attributes => {}}
						hsh
					}
			
			post :purchase_order, :format => 'json', params: { "requested_for"=>Faker::Internet.email, :requester_email => @user.email,:requested_item_values => {"#{item.display_id}"=>{"item_id"=>item.id.to_s}}.merge(construct_ri_values), :id => item.display_id.to_s }
			(assigns[:service_request].requester_id == @user.id).should be_truthy
			result = parse_json(response)
			response.status.should eql(200)
		end

		context 'when invalid requested_email is passed ' do
 			it 'creates service request with logged in user as requester' do
				item = create_service_item_with_additional_items(@category.id)
				first_additional_item = item.item_mappings.first
				construct_ri_values = item.additional_items.inject({}) {|hsh, item|
							hsh["#{item.display_id}"] = {
								:item_id => (item.id).to_s, :quantity => 2.to_s, 
								:requested_item_value_attributes => {}}
							hsh
						}
				post :purchase_order, :format => 'json', params: { :requester_email => "",
				 			:requested_item_values => {"#{item.display_id}"=>{"item_id"=>item.id.to_s}}.merge(construct_ri_values), :id => item.display_id.to_s }
				result = parse_json(response)
				expect(response).to have_http_status(:ok)
				expect(result["service_request"]["requester_id"]).to be User.current.id
    end
	end
    it 'should create SR with custom field', :sidekiq_testing_inline do
      item = create_service_item(@category.id)
      item.fields = [get_field({type: :nested_field})]
      item.save!
			SidekiqWorker.enqueue(CatalogItemFormserv, {item_id: item.id, to_db: true})
      cus_field = item.fields.first
      req_data = {cus_field.name => "category 1", cus_field.nested_fields.first.name => "subcategory 1", cus_field.nested_fields.last.name => "item 1" }
			post :purchase_order, :format => 'json', params: { "requested_for"=>Faker::Internet.email,
					 :requested_item_values => {"#{item.display_id}"=>{"item_id" => item.id.to_s, "requested_item_value_attributes" => req_data }}, :id => item.display_id.to_s }
			response.status.should eql(200)
			(assigns[:service_request]).requested_catalog_items.first.custom_field_values.values.compact.size.should eql(req_data.size)
		end

    it 'should create SR with custom field in subject placeholder checkbox true', :sidekiq_testing_inline do
      item = create_service_item_with_custom_fields(@category.id, {label_value: [:number, :decimal, :checkbox]})
      configs = {'subject' => '{{item.name}} {{custom_field.cf_checkbox}}'}
      item.update(configs: configs)
      SidekiqWorker.enqueue(CatalogItemFormserv, {item_id: item.id, to_db: true})
      req_data = {item.fields.first.name => 123, item.fields.second.name => '123.45', item.fields.last.name => '1' }
      post :purchase_order, :format => 'json', params: { "requested_for" => Faker::Internet.email,
           :requested_item_values => {"#{item.display_id}" => {"item_id" => item.id.to_s, "requested_item_value_attributes" => req_data }}, :id => item.display_id.to_s }
      response.status.should eql(200)
      (assigns[:service_request]).subject.should eql("#{item.name} Yes")
    end

    it "should create SR with custom field in subject placeholder checkbox true formserv_disabled" do
      item = create_service_item_with_custom_fields(@category.id, {label_value: [:number, :decimal, :checkbox]})
      configs = {'subject' => '{{item.name}} {{custom_field.cf_checkbox}}'}
      item.update(configs: configs)
      req_data = {item.fields.first.name => 123, item.fields.second.name => '123.45', item.fields.last.name => '1' }
      post :purchase_order, :format => 'json', params: { "requested_for" => Faker::Internet.email,
           :requested_item_values => {"#{item.display_id}" => {"item_id" => item.id.to_s, "requested_item_value_attributes" => req_data }}, :id => item.display_id.to_s }
      response.status.should eql(200)
    end

    it 'should create SR with custom field in subject placeholder checkbox false', :sidekiq_testing_inline do
      item = create_service_item_with_custom_fields(@category.id, {label_value: [:number, :decimal, :checkbox]})
      configs = {'subject' => '{{item.name}} {{custom_field.cf_checkbox}}'}
      item.update(configs: configs)
      SidekiqWorker.enqueue(CatalogItemFormserv, {item_id: item.id, to_db: true})
      req_data = {item.fields.first.name => 123, item.fields.second.name => '123.45', item.fields.last.name => '0' }
      post :purchase_order, :format => 'json', params: { "requested_for" => Faker::Internet.email,
           :requested_item_values => {"#{item.display_id}" => {"item_id" => item.id.to_s, "requested_item_value_attributes" => req_data }}, :id => item.display_id.to_s }
      response.status.should eql(200)
      (assigns[:service_request]).subject.should eql("#{item.name} No")
    end
		
		it 'creates SR with mandatory custom field', :sidekiq_testing_inline do
			item = create_service_item(@category.id)
			item.fields = [get_field({type: :custom_dropdown})]
			item.save!
			SidekiqWorker.enqueue(CatalogItemFormserv, {item_id: item.id, to_db: true})
			cus_field = item.fields.first
			req_data = {cus_field.name => "category 1" }
			post :purchase_order, :format => 'json', params: { "requested_for"=>Faker::Internet.email,
					 :requested_item_values => {"#{item.display_id}"=>{"item_id" => item.id.to_s, "requested_item_value_attributes" => req_data }}, :id => item.display_id.to_s }
			expect(response).to have_http_status(:success)
			expect(assigns[:service_request].requested_catalog_items.first.custom_field_values.values.first).to eq(req_data[cus_field.name])
		end

    it 'should create SR with lookup field - 1', :sidekiq_testing_inline do
      item = create_service_item_with_lookup_fields(@category.id)
      SidekiqWorker.enqueue(CatalogItemFormserv, {item_id: item.id, to_db: true})
      req_data = {}
      item.fields.each do |field|
        association = LookupFields::Constants::ACCOUNT_ASSOCIATIONS[LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source]]
        req_data[field.name] = field.data_source.eql?(3) ? @account.send(association).where('helpdesk_agent = 1').sample.id.to_s : @account.send(association).sample.id.to_s
      end
      post :purchase_order, :format => 'json', params: { "requested_for"=>Faker::Internet.email,
           :requested_item_values => {"#{item.display_id}"=>{"item_id" => item.id.to_s, "requested_item_value_attributes" => req_data }}, :id => item.display_id.to_s }
      expect(response).to have_http_status(:success)
      expect(@account.requested_catalog_items.find_by(item_id: item.id)).to be_truthy
      expect(@account.requested_catalog_items.find_by(item_id: item.id).lookup_field_value).to be_truthy
      assigns[:service_request].requested_catalog_items.first.custom_field_values.values.each_with_index do |value, index|
        if(value.is_a? String) 
          expect(value).to eq(req_data.values[index]) 
        else
          expect(value[:id]).to eq(req_data.values[index])
        end
      end
    end
	it 'should create SR with lookup field - 2', :sidekiq_testing_inline do
	  item = create_service_item_with_bo_lookup_fields(@category.id)
	  SidekiqWorker.enqueue(CatalogItemFormserv, {item_id: item.id, to_db: true})
	  req_data = {}
	  item.fields.each do |field|
		req_data[field.name] = Account.current.users.last.id
	  end
	  allow_any_instance_of(Catalog::RequestItemsController).to receive(:business_object_choices).and_return([Account.current.users.last.id])
	  post :purchase_order, :format => 'json', params: { "requested_for" => Faker::Internet.email,
	        :requested_item_values => {"#{item.display_id}" => {"item_id" => item.id.to_s, "requested_item_value_attributes" => req_data }}, :id => item.display_id.to_s }
	  expect(response).to have_http_status(:success)
	end

  it 'should not create SR with lookup field - since no matching lego records', :sidekiq_testing_inline do
    item = create_service_item_with_bo_lookup_fields(@category.id)
    SidekiqWorker.enqueue(CatalogItemFormserv, {item_id: item.id, to_db: true})
    req_data = {}
    item.fields.each do |field|
      req_data[field.name] = Account.current.users.last.id
    end
    post :purchase_order, format: 'json', params: { 'requested_for' => Faker::Internet.email,
      requested_item_values: {"#{item.display_id}" => { 'item_id' => item.id.to_s, 'requested_item_value_attributes' => req_data }}, id: item.display_id.to_s }
    expect(response).to have_http_status(:unprocessable_entity)
  end

    it 'should return error for invalid lookup field value', :sidekiq_testing_inline do
			excluded_filters = [:requesters, :agents, :all_users].each_with_object({}) do |source, filters|
				filters[LookupFields::Constants::DATA_SOURCES_BY_TOKEN[source]] = [:portal_ids]
			end
      item = create_service_item_with_lookup_fields(@category.id, {with_conditions:true, exclude_filters: excluded_filters})
      SidekiqWorker.enqueue(CatalogItemFormserv, {item_id: item.id, to_db: true})
      req_data = {}
      item.fields.each do |field|
        association = LookupFields::Constants::ACCOUNT_ASSOCIATIONS[LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source]]
        req_data[field.name] =  @account.send(association).sample.id.to_s
      end
      post :purchase_order, :format => 'json', params: { "requested_for"=>Faker::Internet.email,
           :requested_item_values => {"#{item.display_id}"=>{"item_id" => item.id.to_s, "requested_item_value_attributes" => req_data }}, :id => item.display_id.to_s }
      result = parse_json(response)
      expect(result["errors"]).to be_truthy
      expected = result["status"] == false
      expected.should be_truthy
    end

    it 'Should create SR with custom multiselect dropdown field - HTML format', :sidekiq_testing_inline do
    	item = create_service_item_with_multiselect_dropdown_field(@category.id)
    	SidekiqWorker.enqueue(CatalogItemFormserv, { item_id: item.id, to_db: true })
    	ms_dropdown_choices = item.multi_select_dropdown_fields.first.choices.map(&:id)
    	field_data = { item.fields.first.name => ms_dropdown_choices }
    	post :purchase_order, format: 'html', params: { 'requested_for' => Faker::Internet.email,
           :requested_item_values => { "#{item.display_id}" => { 'item_id' => item.id.to_s, 'requested_item_value_attributes' => field_data } }, id: item.display_id.to_s }
        expect(response).to have_http_status(302)
        expect(assigns[:service_request].requested_catalog_items.first.msf_data(item.multi_select_dropdown_fields.first, :id)).to eq(field_data.values.first)
    end

    it 'Should create SR with custom multiselect lookup field - HTML format', :sidekiq_testing_inline do
    	item = create_service_item_with_multiselect_lookup_field(@category.id)
    	SidekiqWorker.enqueue(CatalogItemFormserv, { item_id: item.id, to_db: true })
    	req_data = {}
      	item.fields.each do |field|
        	association = LookupFields::Constants::ACCOUNT_ASSOCIATIONS[LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source]]
        	req_data[field.name] = field.data_source.eql?(3) ? @account.send(association).where('helpdesk_agent = 1').sample(2).map(&:id).join(',') : @account.send(association).sample(2).map(&:id).join(',')
      	end

      	post :purchase_order, format: 'html', params: { requested_for: Faker::Internet.email,
           requested_item_values: {"#{item.display_id}" => { "item_id" => item.id.to_s, "requested_item_value_attributes" => req_data }}, id: item.display_id.to_s }
      	expect(response).to have_http_status(302)
      	expect(@account.requested_catalog_items.find_by(item_id: item.id)).to be_truthy
      	assigns[:service_request].requested_catalog_items.first.custom_field_values.values.each_with_index do | value, index |
      		choice_ids = value.map { |x|  x[:id] }
      		ms_field_choices = req_data.values.map { |x| x.split(",").map(&:to_i) }
      		expect( choice_ids - ms_field_choices[index] ).to be_empty
      	end
    end

    it 'Should create SR with custom multiselect dropdown field - JSON format', :sidekiq_testing_inline do
    	item = create_service_item_with_multiselect_dropdown_field(@category.id)
    	SidekiqWorker.enqueue(CatalogItemFormserv, { item_id: item.id, to_db: true })
    	ms_dropdown_choices = item.multi_select_dropdown_fields.first.choices.map(&:value)
    	field_data = { item.fields.first.name => ms_dropdown_choices }
    	post :purchase_order, format: 'json', params: { 'requested_for' => Faker::Internet.email,
           :requested_item_values => { "#{item.display_id}" => { 'item_id' => item.id.to_s, 'requested_item_value_attributes' => field_data } }, id: item.display_id.to_s }
        expect(response).to have_http_status(:success)
        expect(assigns[:service_request].requested_catalog_items.first.msf_data(item.multi_select_dropdown_fields.first, :value)).to eq(field_data.values.first)
    end

    it 'Should create SR with custom multiselect dropdown field from Freshcaller', :sidekiq_testing_inline do
    	item = create_service_item_with_multiselect_dropdown_field(@category.id)
    	ms_dropdown_choices = item.multi_select_dropdown_fields.first.choices.map(&:id)
    	field_data = { item.fields.first.name => ms_dropdown_choices.to_json }
    	post :purchase_order, :format => 'json', params: { 'requested_for' => Faker::Internet.email,
           :requested_item_values => { "#{item.display_id}" => { 'item_id' => item.id.to_s, 'requested_item_value_attributes' => field_data } }, id: item.display_id.to_s, internal_api_call: 'true' }
        expect(response).to have_http_status(:success)
        expect(assigns[:service_request].requested_catalog_items.first.msf_data(item.multi_select_dropdown_fields.first, :id)).to eq(JSON.parse(field_data.values.first))
    end

    it 'should liquidate the ticket subject if multiselect is configured in the service item placeholder', :sidekiq_testing_inline do
      item = create_service_item_with_multiselect_dropdown_field(@category.id, {liquidate_subject: true})
      ms_dropdown_choices = item.multi_select_dropdown_fields.first.choices.map(&:id)
      field_data = { item.fields.first.name => Array(ms_dropdown_choices.first).to_json }
      post :purchase_order, :format => 'json', params: { 'requested_for' => Faker::Internet.email,
      :requested_item_values => { "#{item.display_id}" => { 'item_id' => item.id.to_s, 'requested_item_value_attributes' => field_data } }, id: item.display_id.to_s, internal_api_call: 'true' }
      expect(response).to have_http_status(:success)
      expect(JSON.parse(response.body).dig('service_request', 'subject')).to include(item.multi_select_dropdown_fields.first.choices.first.value)
    end
	end

	describe "#return_requested_items" do 

		it "should return all the requested items in a ticket" do
			4.times do
				next_item = create_service_item(@category.id)
				req_item = create_catalog_requested_item(service_request.id, next_item.id, 1)
			end
			get :ticket_request_items, :format => 'json', params: { service_request_id: service_request.display_id }
			expect(response).to be_successful
			service_request.requested_catalog_items.all.each do |req_item|
				response.body.should =~ /#{req_item.item.name}/
			end
		end

	end

	describe "#priority matrix scenarios" do

	  	it "should not apply priority_matrix matrix when feature is enabled" do
	  		@account.priority_matrix.update_attribute(:enabled, true)
	  		post :purchase_order, :format => 'html', params: { :requested_for => Faker::Internet.email, :requested_for_id => "", :is_parent => "", 
				:requested_item_values => { "#{item.display_id}" => { :item_id => "#{item.id}", :requested_item_value_attributes => {  } }}, :id => "#{item.display_id}" }
			path = request[:controller].eql?("support/catalog/items") ? support_ticket_path(assigns[:service_request]) : helpdesk_ticket_path(assigns[:service_request])
			response.should redirect_to path
	  	end

	  	it "should not apply priority_matrix matrix when feature is disabled" do
	  		@account.priority_matrix.update_attribute(:enabled, true)
	  		post :purchase_order, :format => 'html', params: { :requested_for => Faker::Internet.email, :requested_for_id => "", :is_parent => "", 
				:requested_item_values => { "#{item.display_id}" => { :item_id => "#{item.id}", :requested_item_value_attributes => {  } }}, :id => "#{item.display_id}" }
				path = request[:controller].eql?("support/catalog/items") ? support_ticket_path(assigns[:service_request]) : helpdesk_ticket_path(assigns[:service_request])
				response.should redirect_to path
	  	end

	  	after(:each) do
	  		service_request = assigns[:service_request]
			service_request.priority.should eql TicketConstants::PRIORITY_NAMES_BY_KEY.key("medium")
			service_request.urgency.should eql TicketConstants::URGENCY_NAMES_BY_KEY.key("low")
			service_request.impact.should eql TicketConstants::IMPACT_NAMES_BY_KEY.key("low")
	  	end

	end

		it "should redirect_to helpdesk when an agent with group access agent creates a service request for himself " do
			log_in(@group_agent)
			post :purchase_order, :format => 'html', params: { :requester_email => @group_agent.email, :requested_for_email => @group_agent.email, :is_parent => "", 
				:requested_item_values => { "#{item.display_id}" => { :item_id => "#{item.id}", :requested_item_value_attributes => {  } }}, :id => "#{item.display_id}" }
			response.body =~ /redirected/
				
		end

		it "should redirect_to helpdesk tickets with access denied when an agent with group access agent creates a service request for someone else " do
			log_in(@group_agent)
			post :purchase_order, :format => 'html', params: { :requester_email =>Faker::Internet.email, :requested_for_email => Faker::Internet.email, :is_parent => "", 
				:requested_item_values => { "#{item.display_id}" => { :item_id => "#{item.id}", :requested_item_value_attributes => {  } }}, :id => "#{item.display_id}" }
			flash[:notice].should be_eql("You are not allowed to access this page!")
			expect(response).to have_http_status(302)
			expect(response).to redirect_to helpdesk_tickets_url
		end

  def generate_stub(action)
    allow_any_instance_of(RestClient::Request).to receive(:execute).and_return(action)
  end
=begin
	 it "should send approval reminder to  Reminder Service" do
    generate_stub("Accepted")
    default_format = Account.current.date_type(:default_system_format)
    loaner_item = create_service_item(@category.id, {:item_type => 2})
    post :purchase_order, :format => 'html', params: { "requested_for"=>Faker::Internet.email, 
         :requested_item_values => {"#{loaner_item.display_id}"=>{"item_id"=>loaner_item.id,:from_date_date => 1.day.since(Time.now).strftime(default_format),:from_date_time => "9:00am",
         :to_date_date => 1.day.since(Time.now).strftime(default_format),:to_date_time =>"10:00am"}}, :id => loaner_item.display_id }
    sr_id = loaner_item.reload.requested_items.first.service_request_id
    requested_item_id = loaner_item.requested_items.first.id
    account_id = @account.id
    {method: "schedule_task",
                     job_id: "FS_SC_LR_#{account_id}_#{sr_id}",
                     payload: {account_id: account_id, ticket_id: sr_id, reminder: true},
                     webhook_url: "https://scheduler-us.freshservice.com/scheduled_task/loaner_reminder?auth_key=eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9.e30.9OtgXSbdk0tOHp0dbu4g_SixovqnBaf1ploKj7R1L7s" # pragma: allowlist secret
                    }
  end
=end

  context "Mobile API" do
    before(:each) do
      api_login
    end

    it "should response with items index JSON" do
      get :index
      expect(response).to be_successful
      (JSON.parse(response.body).keys & APIHelper::CATALOG_INDEX_KEYS).should be_eql APIHelper::CATALOG_INDEX_KEYS
	end

	it "should show category if it contains items not visible to agent" do
		allow_any_instance_of(User).to receive(:admin_tasks).and_return(true)
		api_login(@group_agent)
		new_category = create_service_category
		create_service_item(new_category.id, agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: {group_id: @group.id})
		get :index
		actual_categories = assigns[:categories].map(&:id)
		assigns[:items].map(&:id)
		expect(actual_categories).to include(new_category.id)
	end

    it "should response with item show JSON" do
      get :show, params: { :id => item.display_id }
      expect(response).to be_successful
      (JSON.parse(response.body).keys & APIHelper::CATALOG_SHOW_KEYS).should be_eql APIHelper::CATALOG_SHOW_KEYS
    end
  end

	describe "#update_stage" do

		it "should update the stage for the requested item" do
			stage = Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:delivered]
			req_item = create_catalog_requested_item(service_request.id,item.id, 1)
			patch :update_stage, params: { :stage => stage, :commit => "Update", :_ => "", :requested_item_id => "#{req_item.id}", 
				:service_request_id => "#{service_request.id}", :id => "#{service_request.display_id}" }
			expect(response).to be_successful
			@account.catalog_items.find(item.id).requested_items.find(req_item.id).stage.should be_eql stage
			JSON.parse(response.body)["success"].should eql true
		end

		it "should update the stage and remarks for the cancelled requested item" do
			stage = Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:cancelled]
			cancellation_remarks = "xyz"
			req_item = create_catalog_requested_item(service_request.id,item.id, 1)
			patch :update_stage, params: { stage: stage, cancellation_remarks: cancellation_remarks,:commit => "Update", :_ => "", :requested_item_id => "#{req_item.id}", 
				:service_request_id => "#{service_request.id}", :id => "#{service_request.display_id}" }
			expect(response).to be_successful
			@account.catalog_items.find(item.id).requested_items.find(req_item.id).stage.should be_eql stage
			@account.catalog_items.find(item.id).requested_items.find(req_item.id).remarks.should be_eql cancellation_remarks
			JSON.parse(response.body)["success"].should eql true
		end

	end

	it "should check the lookup_ids_hash when msf fields and lookup field value is null" do
		sr_item = create_service_item_with_all_dynamic_section_fields(@category.id)
		sr_ticket = create_service_request
		requested_item = requested_item_value(sr_item, sr_ticket)
		multi_select_field_names = []

		sr_item.multi_select_fields.each { |i| multi_select_field_names << i.name }
		lookup_ids_hash = requested_item.lookup_ids_hash

		expect(Hash).to eq(lookup_ids_hash.class)
		multi_select_field_names.each do |name|
			expect(lookup_ids_hash[name]).to eq(nil)
		end
	end

	context "with service item visibility" do
    before { login_admin }
		let(:sd_agent_role) { @account.roles.find_by(name: "IT Agent") }
		let!(:privileged_group) { create_group(@account) }
		let!(:unprivileged_group) { create_group(@account) }
		let!(:privileged_requester_group) { create_requester_group(@account) }
		let!(:unprivileged_requester_group) { create_requester_group(@account) }
		let(:privileged_group_agent) { add_test_agent(@account, {group_id: privileged_group.id, role: sd_agent_role.id}) }
		let(:unprivileged_group_agent) { add_test_agent(@account, group_id: unprivileged_group.id, role: sd_agent_role.id) }
		let!(:privileged_group_user) { add_new_user(@account, requester_group_ids: [privileged_requester_group.id] ) }
		let!(:unprivileged_group_user) { add_new_user(@account, requester_group_ids: [unprivileged_requester_group.id] ) }
		let!(:admin_agent) { add_agent(@account) }
		let!(:category) { create_service_category }
		let!(:privileged_category) { create_service_category }
		let!(:privileged_category_privileged_agent_item) { create_service_item(privileged_category.id, agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: {group_id: privileged_group.id}) }
		let!(:privileged_agent_group_item) { create_service_item(category.id, agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: {group_id: privileged_group.id}) }
		let!(:unprivileged_agent_group_item) { create_service_item(category.id, agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: {group_id: unprivileged_group.id}) }
		let!(:all_agents_requester_item) { create_service_item(category.id) }
		let!(:privileged_requester_group_item) { create_service_item(category.id, group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level], requester_group_visibilities: {group_id: privileged_requester_group.id, }) }
		let!(:unprivileged_requester_group_item) { create_service_item(category.id, group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level], requester_group_visibilities: {group_id: unprivileged_requester_group.id, }) }

		describe "index" do
			it "should show only categories and items which agent has visibility" do
				allow_any_instance_of(User).to receive(:admin_tasks).and_return(true)
				log_in(privileged_group_agent)
				get :index, format: 'html'
				expect(response).to be_successful
				response.should render_template "catalog/request_items/index"
				expected_categories = [category, privileged_category]
				actual_categories = assigns[:categories].map(&:id)
				expect(actual_categories).to include(*expected_categories.map(&:id))
				expect(actual_categories.uniq.length).to eq(actual_categories.length)
			end

			it "should not show category if it contains items not visible to agent" do
				log_in(privileged_group_agent)
				new_category = create_service_category
				new_item = create_service_item(create_service_category.id, agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: {group_id: unprivileged_group.id})
				get :index, format: 'html'
				actual_categories = assigns[:categories].map(&:id)
				actual_items = assigns[:items].map(&:id)
				expect(actual_categories).to_not include(new_category.id)
				expect(actual_items).to_not include(new_item.id)
			end

			it "should show all categories and items which agent with admin role" do
				allow_any_instance_of(User).to receive(:admin_tasks).and_return(true)
				admin_agent = add_test_agent(@account, group_id: unprivileged_group.id)
				log_in(admin_agent)
				get :index, format: 'html'
				expect(response).to be_successful
				response.should render_template "catalog/request_items/index"
				expected_categories = [category, privileged_category]
				actual_categories = assigns[:categories].map(&:id)
				expect(actual_categories).to include(*expected_categories.map(&:id))
				expect(actual_categories.uniq.length).to eq(actual_categories.length)
			end

			it "should not show categories and items which are loaner items for agent" do
				begin
					loaner_category = create_service_category
					loaner_item = create_service_item(loaner_category.id, item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner], agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], group_visibilities_attributes: [{group_id: privileged_group.id, group_type: Catalog::GroupVisibility::GROUP_TYPE[:agent_group]}])
					log_in(privileged_group_agent)
					get :index, format: 'html', params: { restrict_loaner: true }
					expected_categories = assigns[:categories].map(&:id)
					expect(response).to be_successful
					response.should render_template "catalog/request_items/index"
					expect(expected_categories.uniq.length).to eq(expected_categories.length)
					expect(expected_categories).to_not include(loaner_category.id)
					expect(assigns[:items].map(&:id)).to_not include(loaner_item.id)
				ensure
					loaner_category.delete
					loaner_item.delete
				end
			end

			it "should not show categories and items which are loaner items for admin" do
				begin
					loaner_category = create_service_category
					admin_agent = add_test_agent(@account, group_id: unprivileged_group.id)
					loaner_item = create_service_item(loaner_category.id, item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner], agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], group_visibilities_attributes: [{group_id: privileged_group.id, group_type: Catalog::GroupVisibility::GROUP_TYPE[:agent_group]}])
					log_in(admin_agent)
					get :index, format: 'html', params: { restrict_loaner: true }
					expected_categories = assigns[:categories].map(&:id)
					expect(response).to be_successful
					response.should render_template "catalog/request_items/index"
					expect(expected_categories.uniq.length).to eq(expected_categories.length)
					expect(expected_categories).to_not include(loaner_category.id)
					expect(assigns[:items].map(&:id)).to_not include(loaner_item.id)
				ensure
					loaner_category.delete
					loaner_item.delete
				end
			end

			it "should show all categories and items for admin agent" do
				allow_any_instance_of(User).to receive(:admin_tasks).and_return(true)
				admin_agent = add_test_agent(@account, group_id: unprivileged_group.id)
				log_in(admin_agent)
				get :index, format: 'html'
				expect(response).to be_successful
				response.should render_template "catalog/request_items/index"
				expected_categories = [category, privileged_category]
				actual_categories = assigns[:categories].map(&:id)
				expect(actual_categories.uniq.length).to eq(actual_categories.length)
				expect(actual_categories).to include(*expected_categories.map(&:id))
			end
		end

		describe "show" do
			it "should fetch item with group visibility for agent in that item's agent visible group" do
				allow_any_instance_of(described_class).to receive(:item_not_visible?).and_return(false)
				log_in(privileged_group_agent)
				get :show, params: { id: privileged_category_privileged_agent_item.display_id }, format: 'html'
				expect(response).to be_successful
				response.body.should =~ /#{privileged_category_privileged_agent_item.name}/
				expect(assigns[:item].id).to eq(privileged_category_privileged_agent_item.id)
			end

			it "should redirect to catalog request items page when accessing SR without agent visibility" do
				log_in(privileged_group_agent)
				get :show, params: { id: unprivileged_agent_group_item.display_id }, format: 'html'
				expect(flash[:notice]).to eq I18n.t('flash.general.access_denied')
				expect(response).to redirect_to(catalog_request_items_path)
			end

			it "should fetch item from draft workspace when the agent is a draft workspace member when workspace preview is enabled" do
				@draft_workspace = create_workspaces(state: Workspace::WORKSPACE_STATE[:draft])
				ws_info = {
					workspace_info: [
						{ workspace_id: @draft_workspace.display_id, observer_of: [], member_of: [], roles: [] }
					]
				}
				draft_ws_member = add_test_esm_agent(@account, ws_info)
				log_in(draft_ws_member)
				draft_category = create_service_category(nil, workspace_id: @draft_workspace.display_id)
				draft_item = create_service_item(draft_category.id, {workspace_id: @draft_workspace.display_id})
				get :show, params: { id:draft_item.display_id }, format: 'html'
				expect(response).to be_successful
			end

			it "should fetch item part of both draft workspace and visibility settings is agent is a workspace member and workspace preview is enabled" do
				@draft_workspace = create_workspaces(state: Workspace::WORKSPACE_STATE[:draft])
				role_id = Role.find_by(name: 'IT Supervisor').id
				ws_info = {
					workspace_info: [
						{ workspace_id: @draft_workspace.display_id, observer_of: [], member_of: [], roles: [{role_id:role_id}] }
					]
				}
				draft_ws_member = add_test_esm_agent(@account, ws_info)
				log_in(draft_ws_member)
				draft_category = create_service_category(nil, workspace_id: @draft_workspace.display_id)
				draft_item = create_service_item(draft_category.id, agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:workspace_level], agent_workspace_visibilities: {group_id: [@draft_workspace.display_id] })
				get :show, params: { id:draft_item.display_id }, format: 'html'
				expect(response).to be_successful
			end
		end

    it 'should create a SR when logged in agent creates a SR for requester who doesnt have group visibility for the item' do
      log_in(privileged_group_agent)
      post :purchase_order, format: 'html', params: { requester_email: unprivileged_group_user.email, requested_for: unprivileged_group_user.email, requested_item_values: { privileged_requester_group_item.display_id.to_s => { "item_id": privileged_requester_group_item.id, selected: 'true' } }, id: privileged_requester_group_item.display_id }
			expect(assigns[:service_request].requested_catalog_items.map(&:item_id)).to include(privileged_requester_group_item.id)
    end

	it 'should create a SR when logged in agent creates a SR for agent who doesnt have group visibility for the item' do
	  allow_any_instance_of(described_class).to receive(:item_not_visible?).and_return(false)
      log_in(privileged_group_agent)
      post :purchase_order, format: 'html', params: { requester_email: unprivileged_group_agent.email, requested_for: unprivileged_group_agent.email, requested_item_values: { privileged_agent_group_item.display_id.to_s => { "item_id": privileged_agent_group_item.id, selected: 'true' } }, id: privileged_agent_group_item.display_id }
	  expect(assigns[:service_request].requested_catalog_items.map(&:item_id)).to include(privileged_agent_group_item.id)
    end

		context "Mobile API with catalog visibility" do

			it "should show all categories and items if the agent is a admin" do
				allow_any_instance_of(User).to receive(:admin_tasks).and_return(true)
				api_login(admin_agent)
				get :index
				expect(response).to be_successful
				(JSON.parse(response.body).keys & APIHelper::CATALOG_INDEX_KEYS).should be_eql APIHelper::CATALOG_INDEX_KEYS
				actual_categories = assigns[:categories].map(&:id)
				expect(actual_categories.uniq.length).to eq(actual_categories.length)
				expect(actual_categories).to include(*[category.id, privileged_category.id])
			end

			it "should show only categories and items not visible to the agent" do
				allow_any_instance_of(User).to receive(:admin_tasks).and_return(true)
				api_login(privileged_group_agent)
				get :index
				expect(response).to be_successful
				(JSON.parse(response.body).keys & APIHelper::CATALOG_INDEX_KEYS).should be_eql APIHelper::CATALOG_INDEX_KEYS
				actual_categories = assigns[:categories].map(&:id)
				expect(actual_categories.uniq.length).to eq(actual_categories.length)
				expect(actual_categories).to include(*[category.id, privileged_category.id])
			end

			it "should not show categories and items not visible to the agent" do
				api_login(unprivileged_group_agent)
				get :index
				expect(response).to be_successful
				(JSON.parse(response.body).keys & APIHelper::CATALOG_INDEX_KEYS).should be_eql APIHelper::CATALOG_INDEX_KEYS
				actual_categories = assigns[:categories].map(&:id)
				expect(actual_categories.uniq.length).to eq(actual_categories.length)
				expect(actual_categories).to include(category.id)
				expect(actual_categories).to_not include(privileged_category.id)
			end

			it "should show only categories and items not visible to the agent" do
				allow_any_instance_of(User).to receive(:admin_tasks).and_return(true)
				api_login(privileged_group_agent)
				get :index
				expect(response).to be_successful
				(JSON.parse(response.body).keys & APIHelper::CATALOG_INDEX_KEYS).should be_eql APIHelper::CATALOG_INDEX_KEYS
				actual_categories = assigns[:categories].map(&:id)
				expect(actual_categories.uniq.length).to eq(actual_categories.length)
				expect(actual_categories).to include(*[category.id, privileged_category.id])
			end

			it "should not show category if it contains items not visible to agent" do
				api_login(privileged_group_agent)
				new_category = create_service_category
				create_service_item(new_category.id, agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: {group_id: unprivileged_group.id})
				get :index
				actual_categories = assigns[:categories].map(&:id)
				expect(actual_categories).to_not include(new_category.id)
			end

			it "should not show category if it doesn't contain any items" do
				allow_any_instance_of(described_class).to receive(:item_not_visible?).and_return(false)
				api_login(privileged_group_agent)
				get :show, params: { id: privileged_agent_group_item.display_id }
				expect(response).to be_successful
				(JSON.parse(response.body).keys & APIHelper::CATALOG_SHOW_KEYS).should be_eql APIHelper::CATALOG_SHOW_KEYS
				expect(assigns[:item].id).to eq(privileged_agent_group_item.id)
			end

			it "should not show an item agent doesn't have visibility" do
				skip("run this when item is loaded based on permissible item")
				api_login(privileged_group_agent)
				get :show, params: { id: unprivileged_agent_group_item.display_id }
				expect(response).to be_successful
				(JSON.parse(response.body).keys & APIHelper::CATALOG_SHOW_KEYS).should be_eql APIHelper::CATALOG_SHOW_KEYS
				expect(assigns[:item].id).to be(nil)
				expect(flash[:notice]).to be(nil)
			end

			it "should show an item that agent has visibility to" do
				allow_any_instance_of(described_class).to receive(:item_not_visible?).and_return(false)
				api_login(privileged_group_agent)
				get :show, params: { id: privileged_agent_group_item.display_id }
				expect(response).to be_successful
				(JSON.parse(response.body).keys & APIHelper::CATALOG_SHOW_KEYS).should be_eql APIHelper::CATALOG_SHOW_KEYS
				expect(assigns[:item].id).to eq(privileged_agent_group_item.id)
			end

			it "should show any item if agent is admin" do
				allow_any_instance_of(described_class).to receive(:item_not_visible?).and_return(false)
				api_login(admin_agent)
				get :show, params: { id: unprivileged_agent_group_item.display_id }
				expect(response).to be_successful
				(JSON.parse(response.body).keys & APIHelper::CATALOG_SHOW_KEYS).should be_eql APIHelper::CATALOG_SHOW_KEYS
				expect(assigns[:item].id).to eq(unprivileged_agent_group_item.id)
			end

		end
	end

  describe 'Create Service request with requested for config' do
    it 'returns invalid users error message' do
      begin
        department_id = @account.departments.first.id
        category = create_service_category
        service_item = create_service_item(category.id, {item_type: 1, requested_for: {
          conditions: [{name: :department_id, operator: :is, value: department_id.to_s, display_name: :Development}].to_json,
          data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users].to_s,
          override_config: false,
          api_config: {}
        }.to_json })
        post :purchase_order, :format => 'json', params: { 'requested_for' => Faker::Internet.email,
            :requested_item_values => {"#{service_item.display_id}" => {'item_id' => service_item.id.to_s}}, id: service_item.display_id.to_s }
        response_body = JSON.parse(response.body)
        expect(response_body["error_code"]).to eq 400
      end
    end
  end

end
