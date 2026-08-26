require_relative '../../spec_helper'

describe Itil::RelatedTicketsController do
	include TicketHelper
  include GroupHelper
  include RolesHelper
  include AttachmentHelper
  include ConfigHelper
  include Itil::ItilModuleHelper
  include WorkspaceHelper
	include Catalog::ItemHelper
	include BusinessRuleHelper
	include Cmdb::CmdbTestHelper
	include Cmdb::ProductHelper

    setup :activate_authlogic 
		CUSTOM_FIELDS = Helpdesk::TicketField::FIELD_CLASS.keys.map(&:to_s).select { |field| field.include?('custom') }

    before do
			@category = create_service_category
			@account.reload
			@agent.reload
    	log_in(@agent)
			@account.flexifield_def_entries.each { |item| item.destroy }
			@account.ticket_fields.where("helpdesk_ticket_fields.field_type IN ('#{CUSTOM_FIELDS.join("', '")}')").destroy_all
			@account.ticket_fields.where("helpdesk_ticket_fields.field_type IN ('nested_field')").destroy_all
			Account.current.clear_ticket_fields_from_cache
			Account.current.clear_ticket_multi_select_fields_from_cache
    end

      let(:ticket) { create_ticket(
                   :attachments => {
                     :resource => fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                     :description => Faker::Lorem.characters(number: 10)
  	  } ) }

			let(:item) { create_service_item(@category.id) }

			let(:service_request) { create_service_request }

    let(:ticket_with_attachment) do
	    		buffer = ("b" * 1024).freeze				   
				file = Tempfile.new("test_attachment")
				File.open(file.path, 'wb') { |f| f.write buffer }
				create_ticket(:attachments=>{:resource => file})
			end

	let(:ticket_with_cloud_attachment) do
				create_ticket(cloud_file_attachments: {url: "test@sample.com",filename: "test_attachment",application_id: 1})
			end

	let(:ticket_with_multiselect_field) do
		@account.ticket_fields.custom_fields.destroy_all
    	@ms_tkt_field = create_multiselect_dropdown_field
    	field_choices = @ms_tkt_field.picklist_values.pluck(:display_id)
    	create_ticket({ custom_field: { "#{@ms_tkt_field.name}" => field_choices.join(",") } })
	end

	let(:ticket_with_category_values) do
		ticket = create_ticket
		category_value = @account.category_picklist_values.first
		ticket.category = category_value.value
		ticket.sub_category = category_value.sub_picklist_values.first.value
		ticket.item_category = category_value.sub_picklist_values.first.sub_picklist_values.first.value
		ticket.save!
		ticket
	end

	let(:ticket_with_custom_content) do
		@account.ticket_fields.custom_fields.destroy_all
		create_custom_content_field
		create_ticket
	end

	let(:ticket_with_dummy_nested_field_values) do
		@account.ticket_fields.custom_fields.destroy_all
		create_custom_nested_field({ labels: %w(label1 label2 label3) })
		create_ticket({ custom_field: { "label1_#{@account.id}" => 'parent_value1', "label2_#{@account.id}" => 'child_value1', "label3_#{@account.id}" => 'grand_child_1' } })
	end

	let(:ticket_with_valid_nested_field_values) do
		@account.ticket_fields.custom_fields.destroy_all
		create_custom_nested_field({ labels: %w(label4 label5 label6) })
		create_ticket({ custom_field: { "label4_#{@account.id}" => 'Australia', "label5_#{@account.id}" => 'New South Wales', "label6_#{@account.id}" => 'Sydney' } })
	end

	let(:ticket_with_valid_parent_field_and_dummy_child_field_values) do
		@account.ticket_fields.custom_fields.destroy_all
		create_custom_nested_field({ labels: %w(label7 label8 label9) })
		create_ticket({ custom_field: { "label7_#{@account.id}" => 'Australia', "label8_#{@account.id}" => 'child_value2', "label9_#{@account.id}" => 'grand_child_value_2' } })
	end

	let(:ticket_with_valid_parent_field_and_dummy_grand_child_field_values) do
		@account.ticket_fields.custom_fields.destroy_all
		create_custom_nested_field({ labels: %w(label13 label14 label15) })
		create_ticket({ custom_field: { "label13_#{@account.id}" => 'Australia', "label14_#{@account.id}" => 'New South Wales', "label15_#{@account.id}" => 'grand_child_value_3' } })
	end

	let(:ticket_with_custom_dropdown) do
		@account.ticket_fields.custom_fields.destroy_all
		dropdown_field = create_dropdown_field({ field_alias: "custom_related_ticket_dropdown_#{@account.id}", choices: %w[choice1 choice2]})
		sample_choice = dropdown_field.picklist_values.sample
		create_ticket({ custom_field: { "#{dropdown_field.name}" => sample_choice.id }})
	end

	describe "#associate_ticket" do 

		it "should associate_ticket" do
			minor_ticket = create_ticket
			post :associate_ticket, params: { :id => ticket.display_id, :ticket_to_be_associated => minor_ticket.id }
			ticket.minor_tickets_association.first.minor_ticket_id.should be_eql minor_ticket.id
			response.should render_template "itil/shared/tabs/_view_minor_tickets_list" 
		end

		it 'should not associate_ticket' do
			minor_ticket = create_ticket
			@controller.instance_variable_set('@ticket', false)
			expect(ticket.minor_tickets_association).to be_blank
			post :associate_ticket, params: { id: ticket.display_id, ticket_to_be_associated: minor_ticket.id }
			expect(ticket.minor_tickets_association).to be_blank
			expect(response.status).to eq(200)
		end

		it "should child_service_request" do
			expect(controller).to receive(:child_ticket_business_rule_action_configured?).and_return(true)
			expect(controller).to receive(:br_action_resticted?).and_call_original
			item = create_service_item_with_additional_items(@category.id, true)
			first_additional_item = item.item_mappings.first
			construct_ri_values = item.additional_items.each_with_object({}) do |item, hsh|
				hsh["#{item.display_id}"] = { selected: (item.id == first_additional_item.additional_item_id),
																			item_id: item.id, quantity: 2, requested_item_value_attributes: {}}
			end
			post :child_service_request, params: { :id => ticket.display_id, "requested_for" => Faker::Internet.email,
																						requested_item_values: { "#{item.display_id}" => { "item_id" => item.id }}.merge(construct_ri_values) }
			(ticket.minor_tickets_association.where(major_ticket_id: ticket.id).count >= 1).should be true
			response.should render_template "itil/shared/tabs/_view_minor_tickets_list"
		end

		it 'should not create minor ticket association if requester is deleted' do
			allow(controller).to receive(:current_user).and_return(@agent)
			expect(@agent).to receive(:deleted).and_return(true)
			expect(controller).not_to receive(:order_placed)
			item = create_service_item_with_additional_items(@category.id, true)
			first_additional_item = item.item_mappings.first
			construct_ri_values = item.additional_items.each_with_object({}) do |item, hsh|
				hsh["#{item.display_id}"] = { selected: (item.id == first_additional_item.additional_item_id),
																			item_id: item.id, quantity: 2, requested_item_value_attributes: {}}
			end
			expect(ticket.minor_tickets_association.where(major_ticket_id: ticket.id).count).to eq(0)
			post :child_service_request, params: { :id => ticket.display_id, "requested_for" => Faker::Internet.email,
																						requested_item_values: { "#{item.display_id}" => { "item_id" => item.id }}.merge(construct_ri_values) }
			expect(response.status).to eq(200)
			expect(ticket.minor_tickets_association.where(major_ticket_id: ticket.id).count).to eq(0)
		end

		it 'should fail to place order if ticket create fails with error' do
			item = create_service_item_with_additional_items(@category.id, true)
			first_additional_item = item.item_mappings.first
			expect(controller).to receive(:build_hash).exactly(2).times.and_return({priority: 7})
			construct_ri_values = item.additional_items.each_with_object({}) do |item, hsh|
				hsh["#{item.display_id}"] = { selected: (item.id == first_additional_item.additional_item_id),
																			item_id: item.id, quantity: 2, requested_item_value_attributes: {}}
			end
			expect(ticket.minor_tickets_association.where(major_ticket_id: ticket.id).count).to eq(0)
			post :child_service_request, params: { :id => ticket.display_id, "requested_for" => Faker::Internet.email,
																						requested_item_values: { "#{item.display_id}" => { "item_id" => item.id }}.merge(construct_ri_values) }
			expect(response.status).to eq(422)
			expect(ticket.minor_tickets_association.where(major_ticket_id: ticket.id).count).to eq(0)
			expect(JSON.parse(response.body)).to eq({ 'req_item_errors' => 'Requester should have a valid email address' })
		end


		it 'should throw permission denied error if parent ticket already in approved state' do
			service_ticket = create_ticket(ticket_type: 'Service Request')
			allow_any_instance_of(Helpdesk::Ticket).to receive(:approval_status).and_return(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
			expect(controller).not_to receive(:br_action_resticted)
			item = create_service_item_with_additional_items(@category.id, true)
			first_additional_item = item.item_mappings.first
			construct_ri_values = item.additional_items.each_with_object({}) do |item, hsh|
				hsh["#{item.display_id}"] = { selected: (item.id == first_additional_item.additional_item_id),
																			item_id: item.id, quantity: 2, requested_item_value_attributes: {}}
			end
			post :child_service_request, params: { :id => service_ticket.display_id, "requested_for" => Faker::Internet.email,
																						requested_item_values: { "#{item.display_id}" => { "item_id" => item.id }}.merge(construct_ri_values) }
			expect(response.status).to eq(422)
			expect(JSON.parse(response.body)).to eq({ 'req_item_errors' => 'Oops! You are not allowed to create a child ticket.' })
		end

		it 'should throw error if business rule action restricted to create child ticket' do
			br_create_options = { module_type: 1, flags: 13, rule_data: ({ form_type: 3, user_type: 1, rule_type: 3, action_data: ({ action: ([{ name: ([BusinessRules::Constants::ADD_CHILD_TICKET]), property: 'disable' }]) }), condition_data: ({ all: nil }) }) }
			create_business_rule(br_create_options)
			expect(controller).to receive(:br_action_resticted?).and_call_original
			item = create_service_item_with_additional_items(@category.id, true)
			first_additional_item = item.item_mappings.first
			construct_ri_values = item.additional_items.each_with_object({}) do |item, hsh|
				hsh["#{item.display_id}"] = { selected: (item.id == first_additional_item.additional_item_id),
																			item_id: item.id, quantity: 2, requested_item_value_attributes: {}}
			end
			post :child_service_request, params: { :id => ticket.display_id, "requested_for" => Faker::Internet.email,
																						requested_item_values: { "#{item.display_id}" => { "item_id" => item.id }}.merge(construct_ri_values) }
			expect(response.status).to eq(422)
			expect(JSON.parse(response.body)).to eq({ 'req_item_errors' => 'Business rules Business Rules Violated - child ticket creation is not allowed' })
		end

		it 'should test apply workspace' do
			minor_ticket = create_ticket
			patch :apply_workspace, params: {
				id: ticket.display_id,
				child_ticket: {
					id:minor_ticket.id,
					workspace_id: @account.workspaces.primary_workspace.display_id,
				},
				format: 'js'
			}
			response.should be_successful
			response.should render_template "helpdesk/tickets/_child_overlay"
		end

		context 'Access Control associate_child_ticket case' do

			it 'Should not associate_ticket if the user does not have ticket permission - ACL Enabled' do
				restricted_access_role_params = { name: "Ticket_Role_With_Restricted_Access#{(Time.now.to_f * 1000).to_i}",
        			privilege_list: %w(manage_tickets edit_ticket_properties) }
        		restricted_access_role = create_role(restricted_access_role_params)
        		restricted_role_arr = [{ role_id: restricted_access_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }]
        		restricted_access_agent = add_test_agent(@account, { user_roles_attributes: restricted_role_arr })
        		log_in(restricted_access_agent)
        		major_ticket = create_ticket({ responder_id: restricted_access_agent.id })
        		post :associate_ticket, params: { id: major_ticket.display_id, ticket_to_be_associated: ticket.id }
        		response.request.flash.notice.should =~ /You are not allowed to access this page!/
        		restricted_access_agent.destroy
						RoleDeleteService.new({role_obj: restricted_access_role}).call
			end
		end
	end

	describe "#show_child_overlay" do 
  
  		context "when copy_parent is true" do 

			it "should show_child_overlay" do
				get :show_child_overlay, params: { :copy_parent => true.to_s, :id => ticket.display_id }
				response.body.should =~ /"copy_parent_ticket_details" checked/
			end

			it 'should show_child_overlay with ticket type as issue' do
				expect(Workspace).to receive(:incident_disabled_workspaces).and_call_original
				ticket = create_ticket(ticket_type: 'Issue')
				get :show_child_overlay, params: { copy_parent: true.to_s, id: ticket.display_id }
				expect(response.status).to eq(200)
				response.body.should =~ /"copy_parent_ticket_details" checked/
			end

		end

		context "when copy_parent is false" do 

			it "should show_child_overlay" do
				get :show_child_overlay, params: { :copy_parent => false.to_s, :id => ticket.display_id }
				response.body.should =~ /"copy_parent_ticket_details"/
				response.body.should_not =~ /"copy_parent_ticket_details" checked/
			end

		end

		after(:each) { response.should render_template "helpdesk/tickets/_child_overlay" }

	end

	describe "#copy_parent_data" do 

		it "should copy_parent_data" do 
			get :copy_parent_data, params: { :id => ticket.display_id }, :format => 'js'
			response.body.should =~ /#{ticket.name}/
			response.should render_template "helpdesk/tickets/_copy_parent_form"
		end

		it "should copy_parent_data with attachments" do 
			get :copy_parent_data, params: { :id => ticket_with_attachment.display_id }, :format => 'js'
			response.body.should =~ /#{ticket_with_attachment.name}/
            response.body.should =~ /#{ticket_with_attachment.attachments.first.content_file_name}/
            response.body.should =~ /attachment_list/
			response.should render_template "helpdesk/tickets/_copy_parent_form"
		end

		it "should copy_parent_data with cloud attachments" do 
			get :copy_parent_data, params: { :id => ticket_with_cloud_attachment.display_id }, :format => 'js'
			response.body.should =~ /#{ticket_with_cloud_attachment.name}/
            response.body.should =~ /#{ticket_with_cloud_attachment.cloud_files.first.filename}/
            response.body.should =~ /attachment_list/
			response.should render_template "helpdesk/tickets/_copy_parent_form"
		end

		it "should throw error when attachment save fails in copy_parent_data" do 
			tkt = ticket_with_attachment
			allow_any_instance_of(Helpdesk::Attachment).to receive(:save).and_return(false)
			get :copy_parent_data, params: { id: tkt.display_id }, format: 'js'
			response.body.should =~ /Error while attaching/
			response.should render_template "helpdesk/tickets/_copy_parent_form"
		end

		it "should throw error when cloud attachment save fails in copy_parent_data" do 
			tkt = ticket_with_cloud_attachment
			allow_any_instance_of(Helpdesk::CloudFile).to receive(:save).and_return(false)
			get :copy_parent_data, params: { id: tkt.display_id }, format: 'js'
			response.body.should =~ /Error while attaching/
			response.should render_template "helpdesk/tickets/_copy_parent_form"
		end

		# it 'should copy_parent_data with multiselect dropdown field' do
		# 	get :copy_parent_data, id: ticket_with_multiselect_field.display_id, format: 'js'
		# 	response.body.should =~ /#{ticket_with_multiselect_field.name}/
		# 	expect(ticket_with_multiselect_field.all_custom_fields_values(:value)[@ms_tkt_field.name]).to match_array(%w(India Australia England New\ Zealand))
		# 	response.should render_template 'helpdesk/tickets/_copy_parent_form'
		# end

		it 'should copy_parent_data with multilookup field' do
			@account.ticket_fields.all_custom_fields.destroy_all
			ms_lookup_field = create_multi_lookup_field
			test_user = add_test_agent(@account)
			user_ids = [@agent.id, test_user.id]
    		ticket_with_multilookup_field = create_ticket({ custom_field: { "#{ms_lookup_field.name}" => user_ids } })
			get :copy_parent_data, params: { id: ticket_with_multilookup_field.display_id }, format: 'js'
			response.body.should =~ /#{ticket_with_multilookup_field.name}/
			ticket_with_multilookup_field.reload
			expect(ticket_with_multilookup_field.all_custom_fields_values(:id)[ms_lookup_field.name]).to match_array(user_ids)
			expect(ticket_with_multilookup_field.all_custom_fields_values(:value_as_str)[ms_lookup_field.name]).to be_eql([@agent.deactivated_name, test_user.name].join(', '))
			response.should render_template 'helpdesk/tickets/_copy_parent_form'
		end

		it 'should copy_parent_data with lookup field' do
			@account.ticket_fields.all_custom_fields.destroy_all
    	lookup_field = create_ticket_lookup_field
    	ticket_with_lookup_field = create_ticket({ custom_field: { "#{lookup_field.name}" => @agent.id } })
			get :copy_parent_data, params: { id: ticket_with_lookup_field.display_id }, format: 'js'
			response.body.should =~ /#{ticket_with_lookup_field.name}/
			expect(ticket_with_lookup_field.all_custom_fields_values(:id)[lookup_field.name]).to be_eql(@agent.id)
			response.should render_template 'helpdesk/tickets/_copy_parent_form'
		end

		it 'should copy_parent_data with default category field' do
			get :copy_parent_data, params: { id: ticket_with_category_values.display_id }, format: 'js'
			response.body.should =~ /#{ticket_with_category_values.name}/
			response.should render_template 'helpdesk/tickets/_copy_parent_form'
		end

		it 'should copy_parent_data with ticket contains custom content field' do
			get :copy_parent_data, params: { id: ticket_with_custom_content.display_id }, format: 'js'
			expect(response.body).not_to match(/\"dom_type\":\"content\"/)
			response.should render_template 'helpdesk/tickets/_copy_parent_form'
		end

		it 'should copy_parent_data with dummy nested_field' do
			get :copy_parent_data, params: { id: ticket_with_dummy_nested_field_values.display_id }, format: 'js'
			response.body.should =~ /\"label1_#{@account.id}\":{\"val\":\"parent_value1\",/
			response.should render_template 'helpdesk/tickets/_copy_parent_form'
		end

		it 'should copy_parent_data with valid nested field values' do
			get :copy_parent_data, params: { id: ticket_with_valid_nested_field_values.display_id }, format: 'js'
			response.body.should =~ /\"label4_#{@account.id}\":{\"val\":\"Australia\",/
			response.should render_template 'helpdesk/tickets/_copy_parent_form'
		end

		it 'should copy_parent_data with valid parent field value and dummy child field value' do
			get :copy_parent_data, params: { id: ticket_with_valid_parent_field_and_dummy_child_field_values.display_id }, format: 'js'
			response.body.should =~ /\"label7_#{@account.id}\":{\"val\":\"Australia\",/
			response.should render_template 'helpdesk/tickets/_copy_parent_form'
		end

		it 'should copy_parent_data with valid parent field value and dummy grand child field value' do
			get :copy_parent_data, params: { id: ticket_with_valid_parent_field_and_dummy_grand_child_field_values.display_id }, format: 'js'
			response.body.should =~ /\"label13_#{@account.id}\":{\"val\":\"Australia\",/
			response.should render_template 'helpdesk/tickets/_copy_parent_form'
		end

		it 'should copy_parent_data with custom dropdown_field and config item' do
			custom_hw_ci_type = create_ci_type(parent_ci_type: @account.ci_types.hardware.id, ancestry: 3, ancestry_depth: 1)
			item_name = "asset_#{Time.now.to_i}"
			config_item1 = create_config_item(name: "#{item_name}_1", ci_type_id: custom_hw_ci_type.id, requester_id: @agent.id, deleted: true, level_field_attributes: ({ "asset_state_#{@account.ci_types.hardware.id}" => ("#{Cmdb::CmdbHelper::IN_STOCK}") }))
			config_item2 = create_config_item(name: "#{item_name}_2", ci_type_id: custom_hw_ci_type.id, requester_id: @agent.id, level_field_attributes: ({ "asset_state_#{@account.ci_types.hardware.id}" => ("#{Cmdb::CmdbHelper::IN_USE}") }))
			allow_any_instance_of(Helpdesk::Ticket).to receive(:config_items).and_return([config_item1, config_item2])
			allow_any_instance_of(Helpdesk::Ticket).to receive(:cc_email).and_return(nil)
			get :copy_parent_data, params: { id: ticket_with_custom_dropdown.display_id }, format: 'js'
			response.body.should =~ /\"custom_related_ticket_dropdown_#{@account.id}\"/
			response.body.should =~ /\"ci_id\":#{config_item2.id}/
			response.should render_template 'helpdesk/tickets/_copy_parent_form'
		end
	end

	describe "#create_child_ticket" do
		before do
			@account.reload
    end

		let(:attachment_file) do
			buffer = ("b" * 1024).freeze				   
			file = Tempfile.new("test_attachment")
			File.open(file.path, 'wb') { |f| f.write buffer }
			file
		end

		let(:minor_ticket_subject) { Faker::Lorem.sentence }

		describe "when user is not deleted" do 

			let(:minor_ticket) { ticket.minor_tickets_association.first.minor_ticket }

			context "when attachment is new" do

				it "should create_child_ticket" do
					attachment = ticket.attachments.first
					child_ticket_params = create_child_ticket_params(
						:id => ticket.display_id,
						:subject => minor_ticket_subject,
						:attachment_bytes => attachment_file)
					post :create_child_ticket, params: child_ticket_params
					minor_ticket.attachments.should_not be_empty
				end

				it 'should create_child_ticket without tag creation' do
					child_ticket_params = create_child_ticket_params(
						id: ticket.display_id,
						subject: minor_ticket_subject,
						attachment_bytes: attachment_file)
					expect(controller).not_to receive(:create_tags)
					post :create_child_ticket, { params: child_ticket_params.except(:helpdesk) }
					minor_ticket.attachments.should_not be_empty
				end

			end

			context "when attachment is already available" do 

				it "should use existing attachment and create_child_ticket" do
					attachment = create_user_draft_attachment
					child_ticket_params = create_child_ticket_params(
						:id => ticket.display_id,
						:subject => minor_ticket_subject,
						:file =>  attachment.id)
					post :create_child_ticket, params: child_ticket_params
					minor_ticket.attachments.first.content_file_name.should be_eql attachment.content_file_name
				end

			end

			after :each do 
				minor_ticket.subject&.should be_eql minor_ticket_subject
				response.should render_template "itil/shared/tabs/_view_minor_tickets_list"
			end

		end

		describe "when user is deleted" do

			it "should create_child_ticket" do
				(user = add_test_agent).deleted = true
				user.save!
				child_ticket_params = create_child_ticket_params(
					:id => ticket.display_id,
					:email => user.email, 
					:subject => minor_ticket_subject, 
					:attachment => attachment_file)
				post :create_child_ticket, params: child_ticket_params
				ticket.minor_tickets_association.should be_empty
				response.body.should be_blank
			end

		end

		it "should show error when ticket save fails in create_child_ticket" do
			user = add_test_agent
			user.save!
			child_ticket_params = create_child_ticket_params(
					:id => ticket.display_id,
					:email => user.email, 
					:subject => minor_ticket_subject, 
					:attachment_bytes => attachment_file)
			allow_any_instance_of(Helpdesk::Ticket).to receive(:save).and_return(false)
			post :create_child_ticket, params: child_ticket_params
			ticket.minor_tickets_association.should be_empty
			response.body.should =~ /ERROR~~~/
		end

	end

	describe "closure rules" do
		before_all do
			Config.where(config_type: ::Config::TYPES[:closure_rules_ticket]).destroy_all
		end

		before do
			@account.reload
			@agent.reload
		end

		it "should not create_child_ticket in closed or resolved status if closures rules are not satisfied" do
			now = (Time.now.to_f*1000).to_i
			closure_rules = create_ticket_config({:config => {:ticket=>{:incident=>{:closed=>["check_ticket_time_tracker"], :resolved=>[]}, :service_request=>{:closed=>[], :resolved=>[]}}}})
			parent_tkt = create_ticket
			child_ticket_params = create_child_ticket_params(
				:id => parent_tkt.display_id,
				:subject => "Child Ticket #{now}",
				:status => ::Ticket::TicketField::TicketStatus::CLOSED)
			post :create_child_ticket, params: child_ticket_params
			closure_rules.destroy
			@account.tickets.find_by(subject: "Child Ticket #{now}").should_not be_an_instance_of(Helpdesk::Ticket)
			response.body.should include("ERROR~~~")
		end

		it "should create_child_ticket in closed or resolved status if there are no closure rules or closures rules are satisfied" do
			now = (Time.now.to_f*1000).to_i
			closure_rules = create_ticket_config({:config => {:ticket=>{:incident=>{:closed=>["check_ticket_incompleted_tasks"], :resolved=>[]}, :service_request=>{:closed=>[], :resolved=>[]}}}})
			parent_tkt = create_ticket
			child_ticket_params = create_child_ticket_params(
				:id => parent_tkt.display_id,
				:subject => "Child Ticket #{now}",
				:status => ::Ticket::TicketField::TicketStatus::CLOSED)
			post :create_child_ticket, params: child_ticket_params
			closure_rules.destroy
			parent_tkt.minor_tickets_association.first.minor_ticket.status.should be_eql(::Ticket::TicketField::TicketStatus::CLOSED)
			@account.tickets.find_by(subject: "Child Ticket #{now}").should be_an_instance_of(Helpdesk::Ticket)
			response.should render_template "itil/shared/tabs/_view_minor_tickets_list"
		end
	end

  describe '#major_minor_ticket' do
    before do
      @account.reload
		end
    it 'should remove_major_ticket' do
      major_ticket = create_ticket
      search_ticket = create_ticket
      major_ticket.minor_tickets_association.create(minor_ticket_id: ticket.id)
      post :remove_major_ticket, params: { id: ticket.display_id, ticket_to_be_removed: major_ticket.id, search_term: search_ticket.subject[0..3] }
      major_ticket.minor_tickets_association.reload.should be_empty
      response.should render_template 'itil/shared/tabs/_view_minor_tickets'
    end

    it 'should destroy_major_ticket' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        major_ticket = create_ticket
        child_ticket_params = create_child_ticket_params(
          id: major_ticket.display_id,
          subject: 'Child Ticket ',
          status: ::Ticket::TicketField::TicketStatus::OPEN)
        post :create_child_ticket, params: child_ticket_params
        major_ticket.minor_tickets_association.first.minor_ticket_id.should_not be_nil
        initial_queue_size = Sidekiq::Queues.jobs_by_queue['to_fresh_pipe_trial'].size
        major_ticket.destroy!
        current_queue_size = Sidekiq::Queues.jobs_by_queue['to_fresh_pipe_trial'].size
        major_ticket.minor_tickets_association.reload.should be_empty
        expect(current_queue_size).to be > initial_queue_size
      end
    end

    it 'should remove_minor_ticket' do
      minor_ticket = create_ticket
      search_ticket = create_ticket
      ticket.minor_tickets_association.create(minor_ticket_id: minor_ticket.id)
      post :remove_minor_ticket, params: { id: ticket.display_id, ticket_to_be_removed: minor_ticket.id, search_term: search_ticket.subject[0..3] }
      ticket.minor_tickets_association.reload.should be_empty
      response.should render_template 'itil/shared/tabs/_view_related_search_results'
    end

    it 'should destroy_minor_ticket' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        major_ticket = create_ticket
        child_ticket_params = create_child_ticket_params(
          id: major_ticket.display_id,
          subject: 'Child Ticket ',
          status: ::Ticket::TicketField::TicketStatus::OPEN)
        post :create_child_ticket, params: child_ticket_params
        initial_queue_size = Sidekiq::Queues.jobs_by_queue['to_fresh_pipe_trial'].size
        major_ticket.minor_tickets_association.first.minor_ticket_id.should_not be_nil
        minor_ticket = @account.tickets.find_by(id: major_ticket.minor_tickets_association.first.minor_ticket_id)
        minor_ticket.destroy!
        current_queue_size = Sidekiq::Queues.jobs_by_queue['to_fresh_pipe_trial'].size
        major_ticket.minor_tickets_association.reload.should be_empty
        expect(current_queue_size).to be > initial_queue_size
      end
    end

  end

	describe "#search_tickets" do

		before(:each) do
			@search_ticket = create_ticket
			Circuitbox.circuit(:search_service, CircuitConstants.get_config[:search_service]).try_close_next_time
      @stub_post = stub_request(:post, %r{\/query})
                     .to_return(status: 200, body: "{\"total\":1,\"results\":[{\"id\":#{@search_ticket.id},\"document\":\"ticket\"}]}", headers: {})
    end

    after do
			remove_request_stub(@stub_post)
    end

		it "should search_tickets" do
			get :search_tickets, params: { :id => ticket.display_id, :search_term => @search_ticket.subject[0..3] }
			response.body.should =~ /#{@search_ticket.subject}/
			response.should render_template "itil/shared/tabs/_view_related_search_results"
		end

		it "should search_tickets for nmobile" do
			get :search_tickets, params: { :id => ticket.display_id, :search_term => @search_ticket.subject[0..3] }, format: :nmobile
			response.body.should =~ /#{@search_ticket.subject}/
			response.body.should =~ /results/
		end

	end

		describe "#search_tickets restricted feature" do
			before_all do
				@view_ticket_role = create_role({ name: "View_Tkt_role #{(Time.now.to_f * 1000).to_i}",
																					privilege_list: %w(manage_tickets edit_ticket_properties)})
				@restricted_group = create_group(@account, {restricted: true})
				@group_role_arr = [{ role_id: @view_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
				@group_view_agent = add_agent(@account, {user_roles_attributes: @group_role_arr, group_id: @restricted_group.id })
				@restricted_group_ticket_search = create_ticket({ status: 2 }, @restricted_group)
				@restricted_group_ticket = create_ticket({ status: 2 }, @restricted_group)
			end

			before do
				@account.reload
				@agent.reload
				@account.add_feature(:secret_groups)
				Circuitbox.circuit(:search_service, CircuitConstants.get_config[:search_service]).try_close_next_time
				allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return(true)
				@stub_post = stub_request(:post, %r{\/query})
                       .to_return(status: 200, body: "{\"total\":1,\"results\":[{\"id\":#{@restricted_group_ticket_search.id},\"document\":\"ticket\"}]}", headers: {})
      end

			after do
				remove_request_stub(@stub_post)
			end

			it "restricted group agent should able search restricted ticket" do
				log_in(@group_view_agent)
				get :search_tickets, params: { id: @restricted_group_ticket.display_id, search_term: @restricted_group_ticket_search.subject[0..3] }
				response.body.should =~ /#{@restricted_group_ticket_search.subject}/
				response.should render_template "itil/shared/tabs/_view_related_search_results"
			end

			it "should not search restricted tickets" do
				agent = get_admin
				log_in(agent)
				restricted_group_ticket = create_ticket({ status: 2 }, @restricted_group)
				get :search_tickets, params: { id: ticket.display_id, search_term: restricted_group_ticket.subject[0..3] }
				response.body.should_not =~ /#{restricted_group_ticket.subject}/
			end
		end

	context "users without edit ticket properties" do
      it "should not associate_ticket" do
      	no_edit_params = { :name => "Tkt_role_without_edit #{(Time.now.to_f*1000).to_i}",
        :privilege_list => ["manage_tickets"] , :modules_scope => {"tickets_scope"=>"2"} }
        role_without_edit = create_role(no_edit_params)
        @no_edit_tkt_agent = add_test_agent(@account,{role: role_without_edit.id})
        log_in(@no_edit_tkt_agent)
		minor_ticket = create_ticket
		post :associate_ticket, params: { :id => ticket.display_id, :ticket_to_be_associated => minor_ticket.id }
		response.request.flash.notice.should =~ /You are not allowed to access this page!/
	  end
	end

	def create_child_ticket_params(params)
		{
			:id => params[:id],
			:child_ticket => {
				:email => params[:email] || @agent.email,
				:requester_id => @agent.id,
				:subject => params[:subject],
				:ticket_type => "",
				:source =>'0',
				:status => params[:status] || '2',
				:priority => '1',
				:group_id => create_group(@account).id,
				:responder_id => '',
				:department_id => create_itil_department.id,
				:ticket_body_attributes => {
					:description_html => Faker::Lorem.paragraph
				},
				:cmdb_requests_attributes => {
					:item_ids =>""
				},
				:attachments=>[{
					:resource => params[:attachment],
					:bytes => params[:attachment_bytes]
				}]
			},
			:_file => params[:file],
			:helpdesk => {
				:tags => ''
			},
			:cc_emails => ""
		}
	end
end
