# frozen_string_literal: true
require_relative '../../spec_helper'

describe Itil::TicketsController do
	include TicketHelper
  include RolesHelper
  include Itil::ItilModuleHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Cmdb::CmdbTestHelper
  include Catalog::ItemHelper
  include(::Archival::LegoUtil)
  include Ticket::ArchivalHelper
  include Itil::ModulesAssociationHelper

	# ugly hack
	require Rails.root.join('components/ams/spec/helpers/ams/configs_helper.rb')
	include Ams::ConfigsHelper

	setup :activate_authlogic

	before_all do
		create_ci_type( {:parent_ci_type => @account.ci_types.hardware.id, :ancestry => 3, :ancestry_depth => 1} )
		no_edit_params = { :name => "Tkt_role_without_edit #{(Time.now.to_f*1000).to_i}",
        :privilege_list => ["manage_tickets"] , :modules_scope => {"tickets_scope"=>"2"} }
        role_without_edit = create_role(no_edit_params)
        @no_edit_tkt_agent = add_test_agent(@account,{role: role_without_edit.id})
    @ticket = create_ticket
	end

	before do
    @account.reload
		log_in(@agent)
		stub_request(:get, /http:\/\/hypertrail-staging.freshworksapi.com\/api\/v1\/activities\/object\/*/)
			.to_return(status: 200, body: "", headers: {})

		stub_request(:get, /^*\/list_projects*/).to_return(status: 200, body: "{}", headers: {})
		stub_request(:get, /^*\/get_project*/).to_return(status: 200, body: "{}", headers: {})
  end

  let(:time_now) { Time.now.utc }

	let(:itil_ticket) { generate_itil_ticket(@ticket_params || {}) }

	def update_child_ticket(parent_ticket)
		child_ticket = parent_ticket.minor_tickets[0]
		child_ticket.updated_at = 2.years.ago
		child_ticket.status = 5
		child_ticket.save
		child_ticket
	end

  describe 'Archived tickets in related tickets tab' do
    it 'Should return related minor tickets of an archived parent ticket' do
    	Sidekiq::Testing.inline! do
	  	  parent_ticket = create_related_ticket({}, true)
	  	  child_ticket = update_child_ticket(parent_ticket)
	  	  stub_archived_lego_record(parent_ticket.id)
	  	  get :view_tab, params: { id: parent_ticket.display_id, tab_type: ( @tab_type = 'related_tickets') } , format: :nmobile
	  	  result = JSON.parse(response.body)
	  	  expect(result['minor_tickets'].count).to(eq(1))
	  	  expect(result['minor_tickets'][0]['helpdesk_ticket']['id']).to(eq(child_ticket.id))
	  	end
    end

    it 'Should return empty array when archived ticket has no child tickets' do
    	Sidekiq::Testing.inline! do
	  	  parent_ticket = create_ticket({status: 5})
	  	  stub_archived_lego_record(parent_ticket.id)
	  	  get :view_tab, params: { id: parent_ticket.display_id, tab_type: ( @tab_type = 'related_tickets') } , format: :nmobile
	  	  result = JSON.parse(response.body)
	  	  expect(result['minor_tickets'].count).to(eq(0))
	  	end
    end

    it 'Should return related major tickets of an archived child ticket' do
       	Sidekiq::Testing.inline! do
	  	  parent_ticket = create_related_ticket({}, true)
	  	  child_ticket = update_child_ticket(parent_ticket)
				stub_archived_lego_record(child_ticket.id)
	  	  get :view_tab, params: { id: child_ticket.display_id, tab_type: ( @tab_type = 'related_tickets') } , format: :nmobile
	  	  result = JSON.parse(response.body)
	  	  expect(result['major_ticket'].count).to(eq(1))
	  	  expect(result['major_ticket']['helpdesk_ticket']['id']).to(eq(parent_ticket.id))
	  	end
    end

    describe 'when archived is passed as true#' do
      it 'Should return related archived child tickets of an unarchived parent ticket' do
      	Sidekiq::Testing.inline! do
	    	  parent_ticket = create_related_ticket({}, true)
	    	  child_ticket = update_child_ticket(parent_ticket)
	    	  stub_archived_lego_record(child_ticket.id)
	    	  get :view_tab, params: { id: parent_ticket.display_id , archived: true , tab_type: ( @tab_type = 'related_tickets') } , format: :nmobile
	    	  result = JSON.parse(response.body)
	    	  expect(result['minor_tickets'].count).to(eq(1))
	    	  expect(result['minor_tickets'][0]['helpdesk_ticket']['id']).to(eq(child_ticket.id))
	    end
      end

      it 'Should return related archived parent ticket of a unarchived child ticket' do
      	Sidekiq::Testing.inline! do
	    	  parent_ticket = create_related_ticket({}, true)
	    	  child_ticket = update_child_ticket(parent_ticket)
	    	  stub_archived_lego_record(parent_ticket.id)
	    	  get :view_tab, params: { id: child_ticket.display_id , archived: true , tab_type: ( @tab_type = 'related_tickets') } , format: :nmobile
	    	  result = JSON.parse(response.body)
	    	  expect(result['major_ticket'].count).to(eq(1))
	    	  expect(result['major_ticket']['helpdesk_ticket']['id']).to(eq(parent_ticket.id))
	    end
      end
	  end

	  describe 'when archived is passed as false#' do
      it 'Should not return related archived child tickets of an unarchived parent ticket' do
      	Sidekiq::Testing.inline! do
	    	  parent_ticket = create_related_ticket({}, true)
	    	  child_ticket = update_child_ticket(parent_ticket)
	    	  stub_archived_lego_record(child_ticket.id)
	    	  get :view_tab, params: { id: parent_ticket.display_id, tab_type: ( @tab_type = 'related_tickets') } , format: :nmobile
	    	  result = JSON.parse(response.body)
	    	  expect(result['minor_tickets']).to(eq([]))
	   	end
      end

      it 'Should return related archived parent ticket of a unarchived child ticket' do
      	Sidekiq::Testing.inline! do
	    	parent_ticket = create_related_ticket({}, true)
	    	child_ticket = update_child_ticket(parent_ticket)
	    	stub_archived_lego_record(parent_ticket.id)
	    	get :view_tab, params: { id: child_ticket.display_id, tab_type: ( @tab_type = 'related_tickets') } , format: :nmobile
	    	result = JSON.parse(response.body)
	    	expect(result['major_ticket']).to(eq(nil))
	    end
      end
	  end
	end

  describe "problem specific actions" do

		it "#list_problems" do
			get :list_problems, params: { :id => itil_ticket.id }
			assigns[:items].should =~ @account.problems.latest.includes(:problem_status)
			response.should render_template "itil/shared/_link_module"
		end

		 it "should not list the problems for restricted user" do
            custom_role_without_problem = create_role({ name: "Restricted problem role", privilege_list: @agent.abilities - [:view_problems] } )
            new_user = add_agent(@account, { role_ids: ["#{custom_role_without_problem.id}"] })
            log_in(new_user)
            get :list_problems, params: { :id => itil_ticket.id }
            response.body.should =~ /You are not allowed to access this page!/
        end

    it "should list the problems for restricted user if `iam_acces` feature is enabled" do
      custom_role_with_restricted_group = create_role({ name: "Restricted group role", privilege_list: @agent.abilities } )
      new_user = add_agent(@account, { role_ids: ["#{custom_role_with_restricted_group.id}"] })
      log_in(new_user)
      get :list_problems, params: { id: itil_ticket.id }
      assigns[:items].should =~ @account.problems.latest.includes(:problem_status)
      expect(response.status).to be(200)
      response.should render_template "itil/shared/_link_module"
    end

		it "#link_problem" do
			problem = create_problem
			ticket = itil_ticket.ticket
			expect(Itil::Notifier).to receive(:send_with_sidekiq).with(:notify_linking_associations, Itil::EmailNotification::NEW_INCIDENT_ASSOCIATED_TO_PROBLEM, instance_of(Helpdesk::Ticket), instance_of(Itil::Problem), {associated_to: 'incident'}).once
			put :link_problem, params: { :id => ticket.display_id,:itil_item_id => problem.id }
			ticket.reload.problems_attribute_for_getter.should be_eql problem.id
    end

    it 'Should link_problem and return the linked problem' do
			problem = create_problem
			ticket = itil_ticket.ticket
			expect(Itil::Notifier).to receive(:send_with_sidekiq).with(:notify_linking_associations, Itil::EmailNotification::NEW_INCIDENT_ASSOCIATED_TO_PROBLEM, instance_of(Helpdesk::Ticket), instance_of(Itil::Problem), {associated_to: 'incident'}).once
			put :link_problem, params: { id: ticket.display_id, itil_item_id: problem.id }
			ticket.reload.problems_attribute_for_getter.should be_eql problem.id
    end

    it "should not link problem without view privilege" do
			custom_role_without_problem = create_role({ name: "Restricted problem role", privilege_list: @agent.abilities - [:view_problems] } )
			new_user = add_agent(@account, { role_ids: ["#{custom_role_without_problem.id}"] })
			log_in(new_user)
			problem = create_problem
			ticket = itil_ticket.ticket
      put :link_problem, params: { id: ticket.display_id, itil_item_id: problem.id }
			ticket.problems_attribute_for_getter.should_not be_present
    end

		describe "#unlink_problem" do

			it "should unlink problem" do
				ticket = itil_ticket.ticket
				problem = create_problem
				map_itil_records(ticket, problem.id, :problem, :link)
				expect(Itil::Notifier).to receive(:send_with_sidekiq).with(:notification_for_detaching_association, Itil::EmailNotification::INCIDENT_DETACHED_FROM_PROBLEM, instance_of(Helpdesk::Ticket), instance_of(Itil::Problem), {associated_to: 'incident'}).once
				put :unlink_problem, params: {id: ticket.display_id, module_id: problem.id}
				ticket.reload.problems_attribute_for_getter.should be_nil
				response.should redirect_to helpdesk_ticket_path(ticket, :anchor => 'associations')
      end

			it "should not unlink problem without view privilege" do
				custom_role_without_problem = create_role({ name: "Restricted problem role", privilege_list: @agent.abilities - [:view_problems] } )
				new_user = add_agent(@account, { role_ids: ["#{custom_role_without_problem.id}"] })
				log_in(new_user)
				ticket = itil_ticket.ticket
				problem = create_problem
				map_itil_records(ticket, problem.id, :problem, :link)
				put :unlink_problem, params: {id: ticket.display_id, module_id: problem.id}
				ticket.problems_attribute_for_getter.should be_present
			end

		end

  end

	describe "#list_changes" do

		context "when type is change" do

			before_all do
				@change_cause = create_change
			end

			it "should list changes without change_cause" do
				map_itil_records(itil_ticket.ticket, @change_cause.id, :change_cause, :link)
				get :list_changes, params: { :id => itil_ticket.ticket.display_id, :type => "changes" }
				assigns[:items].should =~ @account.itil_changes.visible.changes_for_incident(@change_cause.display_id,
					@account.id).includes(:change_status)
				response.should render_template "itil/shared/_link_module"
			end

			it "should not list the changes for restricted user" do
	           custom_role_without_change =create_role({ :name => "Restricted changes role",   :privilege_list => @agent.abilities - [:view_changes] } )
	           new_user = add_agent(@account, { role_ids: ["#{custom_role_without_change.id}"] })
	           log_in(new_user)
	           get :list_changes, params: { :id => itil_ticket.ticket.display_id, :type => "changes" }
	           response.body.should =~ /You are not allowed to access this page!/
	        end

		end

		context "when type is change_cause" do

			before_all do
				@change = create_change
			end

			it "should list changes without changes" do
				map_itil_records(itil_ticket.ticket, @change.id, :change, :link)
				get :list_changes, params: { :id => itil_ticket.ticket.display_id, :type => "change_cause" }
				assigns[:items].should =~ @account.itil_changes.visible.changes_for_incident(@change.display_id,
					@account.id).includes(:change_status)
				response.should render_template "itil/shared/_link_module"
			end

		end
	end

	describe "#link_change" do

		let(:change) { create_change }

		it "should link change" do
			@ticket = itil_ticket.ticket
			item = change
			expect(Itil::Notifier).to receive(:send_with_sidekiq).with(:notify_linking_associations, Itil::EmailNotification::NEW_INCIDENT_ASSOCIATED_TO_CHANGE, instance_of(Helpdesk::Ticket), instance_of(Itil::Change), {associated_to: 'incident'}).at_least(:once)
			put :link_change, params: { id: @ticket.display_id, itil_item_id: item.id, type: 'changes' }
			itil_ticket.ticket.reload.changes_attribute_for_getter.should be_eql [change.id]
			response.should redirect_to helpdesk_ticket_path(@ticket, anchor: 'associations')
    end

		it "should not link change without view privilege" do
			custom_role_without_problem = create_role({ name: "Restricted problem role", privilege_list: @agent.abilities - [:view_changes] } )
			new_user = add_agent(@account, { role_ids: ["#{custom_role_without_problem.id}"] })
			log_in(new_user)
			@ticket = itil_ticket.ticket
			item = change
			put :link_change, params: { id: @ticket.display_id, itil_item_id: item.id, type: 'changes' }
			itil_ticket.ticket.changes_attribute_for_getter.should_not be_present
		end

		it "should link change cause" do
			@ticket = itil_ticket.ticket
			item = change
			expect(Itil::Notifier).to receive(:send_with_sidekiq).with(:notify_linking_associations, Itil::EmailNotification::NEW_INCIDENT_ASSOCIATED_TO_CHANGE, instance_of(Helpdesk::Ticket), instance_of(Itil::ChangeCause), {associated_to: 'incident'}).once
			put :link_change, params: { id: @ticket.display_id, itil_item_id: item.id, type: 'change_causes' }
			itil_ticket.ticket.reload.change_causes_attribute_for_getter.should be_eql [change.id]
			response.should redirect_to helpdesk_ticket_path(@ticket, anchor: 'associations')
		end
	end

	describe "#unlink_change" do

		describe "should unlink change" do

			it "should unlink change" do
				ticket = itil_ticket.ticket
				change = create_change
				map_itil_records(ticket, change.id, :change, :link)
				put :unlink_change, params: { id: ticket.display_id, type: 'changes', module_id: change.id }
				ticket.reload.changes_attribute_for_getter.should be_empty
				response.should redirect_to helpdesk_ticket_path(ticket, anchor: 'associations')
			end

			it "should not unlink change without view privilege" do
				custom_role_without_problem = create_role({ name: "Restricted problem role", privilege_list: @agent.abilities - [:view_changes] } )
				new_user = add_agent(@account, { role_ids: ["#{custom_role_without_problem.id}"] })
				log_in(new_user)
				ticket = itil_ticket.ticket
				change = create_change
				map_itil_records(ticket, change.id, :change, :link)
				put :unlink_change, params: { id: ticket.display_id, type: 'changes', module_id: change.id }
				itil_ticket.ticket.changes_attribute_for_getter.should be_present
			end
		end

		describe "should unlink change_cause" do

			it 'should unlink change cause' do
				ticket = itil_ticket.ticket
				change = create_change
				map_itil_records(ticket, change.id, :change_cause, :link)
				put :unlink_change, params: { id: ticket.display_id, type: 'change_causes', module_id: change.id }
				ticket.reload.change_causes_attribute_for_getter.should be_empty
				response.should redirect_to helpdesk_ticket_path(ticket, anchor: 'associations')
			end
		end

	end

	describe '#load_detach' do
		context 'when type is problem' do
			it 'should load_detach problem' do
				ticket = itil_ticket.ticket
				problem = create_problem
				map_itil_records(ticket, problem.id, :problem, :link)
				get :load_detach, params: { id: ticket.display_id, type: 'problem' }
			end
		end

		after(:each) { response.should render_template "itil/shared/_detach_module" }

	end

	describe '#invalid load_detach' do
		it 'should not render anything if load_detach params type is invalid' do
			allow(controller).to receive(:render).and_return(true)
			allow(controller).to receive(:params).and_return({ id: itil_ticket.ticket.display_id, type: 'invalid', controller: 'itil/tickets', action: 'load_detach' }.with_indifferent_access)
			allow(controller).to receive(:destination_path).with('invalid').and_return(true)
			get(:load_detach, params: { id: itil_ticket.ticket.display_id, type: 'problem' })
			expect(response.status).to eq(200)
		end
	end

    describe "#load_detach for project type" do
	    context "when type is project" do
			it "should load_detach problem" do
              project = create_project
			  @ticket_params = { :project_id => project["id"] }
              itil_ticket = generate_itil_ticket(@ticket_params)
              stub_request(:get, /^*\/get_project*/).to_return(status: 200, body: {object: project}.to_json, headers: {})
			  get :load_detach, params: { :id => itil_ticket.ticket.display_id, :type =>"project", module_id:  project["id"] }
			end
		end
		after(:each) { response.should render_template "itil/shared/_detach_project_link" }
	end

	describe "#central payload changes for change association" do

		before_all do
		  @change = create_change
		end

		it "Central payload has attached key for change_cause association" do
			@itil_ticket = itil_ticket
			Sidekiq::Testing.fake! do
			  Sidekiq::Worker.clear_all
			  @itil_ticket.update(change_cause_id: @change.id)
			end
			central_payload_param = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
			central_payload_param.each { |x| x.deep_symbolize_keys! }
			central_payload_param = central_payload_param.select { |x| x[:args][0][:params][:class_name] == 'Helpdesk::Ticket' }.first[:args][0][:params]
			attached_hash = {type: @change.class.to_s, id: @change.id, name: @change.subject, display_id: @change.display_id, mapping_type: 'ticket_change_cause'}
			attached_association_hash = [{type: @change.class.to_s, id: @change.display_id, name: @change.subject, mapping_type: 'ticket_change_cause'}]
			assert_equal attached_hash, central_payload_param[:central_changes][:model_changes][:attached]
			assert_equal attached_association_hash, central_payload_param[:central_changes][:model_changes][:attached_association]
	    end

	    it "Central payload has detached key for change_cause dis-association" do
	    	@itil_ticket = itil_ticket
	    	@itil_ticket.update(change_cause_id: @change.id)
	    	Sidekiq::Testing.fake! do
	    		Sidekiq::Worker.clear_all
	    		@itil_ticket.update(change_cause_id: nil)
	    	end
	    	central_payload_param = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
	    	central_payload_param.each { |x| x.deep_symbolize_keys! }
	    	central_payload_param = central_payload_param.select { |x| x[:args][0][:params][:class_name] == 'Helpdesk::Ticket' }.first[:args][0][:params]
	    	detached_hash = {type: @change.class.to_s, id: @change.id, name: @change.subject, display_id: @change.display_id, mapping_type: 'ticket_change_cause'}
	    	detached_association_hash = [{type: @change.class.to_s, id: @change.display_id, name: @change.subject, mapping_type: 'ticket_change_cause'}]
	    	assert_equal detached_hash, central_payload_param[:central_changes][:model_changes][:detached]
	    	assert_equal detached_association_hash, central_payload_param[:central_changes][:model_changes][:detached_association]
	    end

	    it "Central payload has attached key for change association" do
	    	@itil_ticket = itil_ticket
			Sidekiq::Testing.fake! do
			  Sidekiq::Worker.clear_all
			  @itil_ticket.update(change_id: @change.id)
			end
			central_payload_param = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
			central_payload_param.each { |x| x.deep_symbolize_keys! }
			central_payload_param = central_payload_param.select { |x| x[:args][0][:params][:class_name] == 'Helpdesk::Ticket' }.first[:args][0][:params]
			attached_hash = {type: @change.class.to_s, id: @change.id, name: @change.subject, display_id: @change.display_id, mapping_type: 'ticket_change'}
			attached_association_hash = [{type: @change.class.to_s, id: @change.display_id, name: @change.subject, mapping_type: 'ticket_change'}]
			assert_equal attached_hash, central_payload_param[:central_changes][:model_changes][:attached]
			assert_equal attached_association_hash, central_payload_param[:central_changes][:model_changes][:attached_association]
	    end

	    it "Central payload has detached key for change dis-association" do
	    	@itil_ticket = itil_ticket
	    	@itil_ticket.update(change_id: @change.id)
	    	Sidekiq::Testing.fake! do
	    		Sidekiq::Worker.clear_all
	    		@itil_ticket.update(change_id: nil)
	    	end
	    	central_payload_param = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
	    	central_payload_param.each { |x| x.deep_symbolize_keys! }
	    	central_payload_param = central_payload_param.select { |x| x[:args][0][:params][:class_name] == 'Helpdesk::Ticket' }.first[:args][0][:params]
	    	detached_hash = {type: @change.class.to_s, id: @change.id, name: @change.subject, display_id: @change.display_id, mapping_type: 'ticket_change'}
	    	detached_association_hash = [{type: @change.class.to_s, id: @change.display_id, name: @change.subject, mapping_type: 'ticket_change'}]
	    	assert_equal detached_hash, central_payload_param[:central_changes][:model_changes][:detached]
	    	assert_equal detached_association_hash, central_payload_param[:central_changes][:model_changes][:detached_association]
	    end

	    it "central payload when problem, change and change_cause associated to a ticket" do
	    	@itil_ticket = itil_ticket
	    	change_cause = create_change
	    	problem = create_problem
	    	Sidekiq::Testing.fake! do
	    		Sidekiq::Worker.clear_all
	    		@itil_ticket.update(change_id: @change.id, change_cause_id: change_cause.id, problem_id: problem.id)
	    	end
	    	central_payload_param = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
	    	central_payload_param.each { |x| x.deep_symbolize_keys! }
	    	central_payload_param = central_payload_param.select { |x| x[:args][0][:params][:class_name] == 'Helpdesk::Ticket' }.first[:args][0][:params]
	    	attached_association_hash = [{type: change_cause.class.to_s, id: change_cause.display_id, name: change_cause.subject, mapping_type: 'ticket_change_cause'}, {type: @change.class.to_s, id: @change.display_id, name: @change.subject, mapping_type: 'ticket_change'}, {type: problem.class.to_s, id: problem.display_id, name: problem.subject, mapping_type: 'ticket_problem'}]
	    	assert_equal attached_association_hash, central_payload_param[:central_changes][:model_changes][:attached_association]
	    end

	end

	describe "#view_tabs" do

		before(:each) do
			allow_any_instance_of(Itil::TicketsController).to receive(:load_activities).and_return([])
    end

		let(:ticket) { generate_itil_ticket.ticket }

		it("should render activity tab") { @tab_type = 'activity' }
		it("should render approval tab") { @tab_type = 'approval' }
		it("should render ci tab") { @tab_type = 'ci' }
		it("should render requested_items tab") { @tab_type = 'requested_items' }
		it("should render tasks tab") { @tab_type = 'tasks' }
		it("should render and assign suggested_tickets") { @tab_type = 'related_tickets' }

		after do
			get :view_tab, params: { :tab_type => @tab_type, :id => ticket.display_id }
			response.should render_template "itil/shared/tabs/_view_#{@tab_type}"
			assigns[:suggested_tickets].should_not(be_nil) if @tab_type.eql?('related_tickets')
		end

	end

	describe "#fulfill_service_request" do

		before do
			@service_request = create_service_request
			@category = create_service_category
			@service_item = create_service_item(@category.id, {ci_type_id: Cmdb::CiType.hardware.id})
			@req_item = create_catalog_requested_item(@service_request.id, @service_item.id, 1) # 1 signifies is_parent
		end

		after do
			@req_item.destroy
			@service_item.destroy
			@category.destroy
			@service_request.destroy
		end

		it "should display fulfill request button for items with hardware ci type" do
			get :view_tab, params: { :tab_type => 'requested_items', :id => @service_request.display_id }
			response.should render_template "itil/shared/tabs/_view_requested_items"
			response.body.should =~ /Fulfill Request/
		end

		it "should not display fulfill request button for items with no ci type" do
			@service_item.ci_type_id = nil
			@service_item.save
			get :view_tab, params: { :tab_type => 'requested_items', :id => @service_request.display_id }
			response.should render_template "itil/shared/tabs/_view_requested_items"
			response.body.should_not =~ /fulfill_req_#{@req_item.id}/
		end

		it "should display disabled fulfill request button for closed tickets" do
			@service_request.status = 5
			@service_request.save
			get :view_tab, params: { :tab_type => 'requested_items', :id => @service_request.display_id }
			response.should render_template "itil/shared/tabs/_view_requested_items"
			response.body.should =~ /Fulfill Request/
			response.body.should =~ /disabled/
		end

	end

	# nmobile
	it "should show tabs for nmobile" do
		get :view_tab, params: { :tab_type => 'cis', :id => generate_itil_ticket.ticket.display_id }, format: :nmobile
		expect(response).to be_successful
	end

	describe "#rhs_menu" do

		before_all do
			@account.features.alert_management.create
			save_alert_config
		end

		it "should show count of each tab" do
			keys = %w(related_tickets tasks ci alert).freeze
			ticket = create_ticket(source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts])
			allow_any_instance_of(Ams::TicketService).to receive(:alert_count).and_return(1)
			get :rhs_menu, params: { id: ticket.display_id }, format: :nmobile
			expect(response).to be_successful
			response_hash = JSON.parse(response.body)
			response_hash['sub_menu_items'].map { |tab| tab['type'] }.should be_eql keys
		end

		it "should show count of each tab - when cmdb feature is not present" do
			@account.features.cmdb.destroy
			keys = %w(related_tickets tasks alert).freeze
			ticket = create_ticket(source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts])
			allow_any_instance_of(Ams::TicketService).to receive(:alert_count).and_return(1)
			get :rhs_menu, params: { id: ticket.display_id }, format: :nmobile
			expect(response).to be_successful
			response_hash = JSON.parse(response.body)
			response_hash['sub_menu_items'].map { |tab| tab['type'] }.should be_eql keys
			@account.features.cmdb.create
		end

		it "should show count of each tab for archived tickets" do
			ticket = create_ticket(status: 5)
			allow(Config).to(receive(:archival).and_return(Config.new( config: ({ archive_ticket_after: 0 }))))
			allow_any_instance_of(Account).to(receive(:ticket_archival?).and_return(true))
			Archive::TicketWorker.new.perform( ticket_id: ticket.id)
			get :rhs_menu, params: { id: ticket.display_id }, format: :nmobile
			expect(response).to be_successful
		end

		it "should not have alert tab if ticket source is not ams" do
			ticket = create_ticket
			get :rhs_menu, params: { id: ticket.display_id }, format: :nmobile
			expect(response).to be_successful
			response_hash = JSON.parse(response.body)
			alert_tab = response_hash['sub_menu_items'].select { |tab| tab['type'] == 'alert' }.first
			alert_tab.should be_nil
		end
	end

	describe "#attach_ci" do

		it "should attach a config item" do
			cis = []
			5.times { cis << @account.ci_types.sample.config_items.create(name: Faker::Name.name) }
			put :attach_ci, params: { id: (ticket = itil_ticket.ticket).display_id, helpdesk_ticket: { cmdb_requests_attributes: { item_ids: cis.map(&:id) } } }, format: 'js'
			( ticket.cmdb_requests.map(&:item_id) & cis.map(&:id) ).length.should be_eql 5
			response.should render_template "itil/shared/_attach_ci"
		end

		it "should attach a config item for loaner SR" do
			service_request = create_service_request
			category = create_service_category
			loaner_item = create_service_item(category.id, {item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner]})
			req_item = create_catalog_requested_item(service_request.id, loaner_item.id, 1) # 1 signifies is_parent
			allow_any_instance_of(Catalog::RequestedItem).to receive(:loaned?).and_return(:true)
			cis = [loaner_item]
			put :attach_ci, params: { id: (service_request).display_id, helpdesk_ticket: { cmdb_requests_attributes: { item_ids: cis.map(&:id) } } }, format: 'js'
			# (service_request.cmdb_requests.map(&:item_id) & cis.map(&:id)).length.should be_eql 1
			response.should render_template "itil/shared/_attach_ci"
		end

	it "should not attach a config item if item is wrong" do
	  put :attach_ci, params: { id: (ticket = itil_ticket.ticket).display_id, helpdesk_ticket: { cmdb_requests_attributes: { item_ids: [Faker::Name.name] } } }, format: 'js'
      ( ticket.cmdb_requests.map(&:item_id) ).length.should be_eql 0
	end

    it "should not attach a config_item if already attached" do
			cis = []
      5.times { cis << @account.ci_types.sample.config_items.create(name: Faker::Name.name) }
			ticket = create_ticket
      ticket.cmdb_requests_attributes = { item_ids: cis.map(&:id).join(",") }.stringify_keys!
      2.times { cis << @account.ci_types.sample.config_items.create(name: Faker::Name.name) }
			put :attach_ci, params: { id: (ticket = itil_ticket.ticket).display_id, helpdesk_ticket: { cmdb_requests_attributes: { item_ids: cis.map(&:id) } } }, format: 'js'
      ( ticket.reload.cmdb_requests.map(&:item_id) & cis.map(&:id) ).length.should be_eql 7
			( ticket.cmdb_requests.map(&:item_id) & cis.map(&:id) ).should =~ cis.map(&:id)
			response.should render_template "itil/shared/_attach_ci"
    end

		context "when auto ticket impact is enabled" do

			before_all do
				@account.features.auto_ticket_impact_switch.create
			end

			it "should not downgrade ticket's impact when a lower impact asset is attached" do
					cis = []
					cis << @account.ci_types.sample.config_items.create(name: Faker::Name.name,
						impact: Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low])
					high_impact_ticket = generate_itil_ticket.ticket
					high_impact_ticket.update_attribute(:impact, Helpdesk::Ticket::IMPACT_KEYS_BY_TOKEN[:high])
					put :attach_ci, params: { id: high_impact_ticket.display_id,
						helpdesk_ticket: {
							cmdb_requests_attributes: {
								item_ids: cis.map(&:id)
							}
						} },
						format: 'js'
					(high_impact_ticket.cmdb_requests.map(&:item_id) & cis.map(&:id)).length.should be_eql 1
					response.should render_template "itil/shared/_attach_ci"
					high_impact_ticket.reload.impact.should be_eql Helpdesk::Ticket::IMPACT_KEYS_BY_TOKEN[:high]
			end

			it "should not downgrade ticket's impact when multiple lower impact assets are attached" do
					cis = []
					cis << @account.ci_types.sample.config_items.create(name: Faker::Name.name,
						impact: Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low])
					cis << @account.ci_types.sample.config_items.create(name: Faker::Name.name,
						impact: Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:medium])
					cis << @account.ci_types.sample.config_items.create(name: Faker::Name.name,
						impact: Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low])
					high_impact_ticket = generate_itil_ticket.ticket
					high_impact_ticket.update_attribute(:impact, Helpdesk::Ticket::IMPACT_KEYS_BY_TOKEN[:high])
					put :attach_ci, params: { id: high_impact_ticket.display_id,
						helpdesk_ticket: {
							cmdb_requests_attributes: {
								item_ids: cis.map(&:id)
							}
						} },
						format: 'js'
					(high_impact_ticket.cmdb_requests.map(&:item_id) & cis.map(&:id)).length.should be_eql 3
					response.should render_template "itil/shared/_attach_ci"
					high_impact_ticket.reload.impact.should be_eql Helpdesk::Ticket::IMPACT_KEYS_BY_TOKEN[:high]
			end

		end
	end

	it "should render_activities requested_items" do
		get :render_activities, params: { :id => itil_ticket.ticket.display_id, tab_type: 'requested' }
		expect(response).to be_successful
		response.should render_template "itil/shared/tabs/_view_requested_items"
	end

	it "should list_projects" do
		request.env["SHARD"] = ShardMapping.first
		get :list_projects, params: { :id => itil_ticket.ticket.display_id }
		expect(response).to be_successful
		response.should render_template "itil/shared/_link_project"
	end

	it "should link_project" do
		project = create_project
		post :link_project, params: { :id => itil_ticket.ticket.display_id, project_id: project['id'] }
		response.should redirect_to helpdesk_ticket_path(itil_ticket.ticket, :anchor => 'associations')
		itil_ticket.reload.project_id.should be_eql project['id']
	end

	it "should unlink_project" do
		project = create_project
		ticket = generate_itil_ticket.ticket
		ticket.link_project(project['id'])
		post :unlink_project, params: { :id => ticket.display_id, project_id: project['id'] }
		response.should redirect_to helpdesk_ticket_path(ticket, :anchor => 'associations')
		itil_ticket.reload.project_id.should be_nil
	end

	it "should load_detach project" do
		project = create_project
		@ticket_params = { :project_id => project['id'] }
		stub_request(:get, /^*\/get_project*/).to_return(status: 200, body: {object: project}.to_json, headers: {})
		get :load_detach, params: { :id => itil_ticket.ticket.display_id, :type =>"project", module_id:  project["id"] }
		response.should render_template "itil/shared/_detach_project_link"
	end

	it "should replace a config item" do
		category = create_service_category
		sr = create_service_request
		4.times do
			next_item = create_service_item(category.id)
			req_item = create_catalog_requested_item(sr.id, next_item.id, 1)
		end
		cis = []
		5.times { cis << @account.ci_types.sample.config_items.create(:name => Faker::Name.name) }
		put :replace_ci, params: { :id => sr.display_id, :helpdesk_ticket => { :cmdb_requests_attributes => { :item_ids => cis.map(&:id).join(",") } } }, :format => 'js'
		response.should render_template "itil/shared/_replace_ci"
	end

	it "should drop_notifications" do
		post :drop_notifications, params: { id: itil_ticket.ticket.display_id }, format: :json
		expect(response).to be_successful
	end

	it 'should not set drop notifications' do
		allow(Time).to receive(:now).and_return(time_now)
		expect($redis_alerts).not_to receive(:set)
		allow_any_instance_of(Helpdesk::Ticket).to receive(:created_at).and_return(time_now - 1.day)
		post :drop_notifications, params: { id: itil_ticket.ticket.display_id }, format: :json
	end

	it "should record_notifications" do
		post :record_notifications, params: { id: itil_ticket.ticket.display_id }, format: :json
		expect(response).to be_successful
	end

    it "should notifications_status for alert ticket" do
		ticket = create_ticket
		allow_any_instance_of(Helpdesk::Ticket).to receive(:alert?).and_return(true)
		get :notifications_status, params: { id:  ticket.display_id }, format: :json
		expect(response).to be_successful
	end

	it "should notifications_status" do
		ticket = create_ticket
		get :notifications_status, params: { id: ticket.display_id }, format: :json
		expect(response).to be_successful
	end

	it 'should return notification status as 0 if snooze alert notification is set' do
		allow_any_instance_of(Helpdesk::Ticket).to receive(:alert?).and_return(true)
		allow_any_instance_of(Helpdesk::Ticket).to receive(:created_at).and_return(time_now)
		expect($redis_alerts).to receive(:get).and_return(true)
		get(:notifications_status, params: { id: @ticket.display_id }, format: :json)
		expect(JSON.parse(response.body)['notification_status']).to eq(0)
	end

	it 'should thrown access denied error while loading ticket' do
		allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
		expect(controller).to receive(:access_denied)
		get(:notifications_status, params: { id: @ticket.display_id }, format: :json)
		expect(JSON.parse(response.body)['access_denied']).to eq(true)
	end

	context "when the user does not have edit ticket properties privileges" do

      it "should not link problem" do
  	    log_in(@no_edit_tkt_agent)
        problem = create_problem
		ticket = itil_ticket.ticket
		put :link_problem, params: { :id => ticket.display_id,:itil_item_id => problem.id }
		response.request.flash.notice.should =~ /You are not allowed to access this page!/
      end

      it "should not link change " do
      	log_in(@no_edit_tkt_agent)
        @ticket = itil_ticket.ticket
		put :link_change, params: { :id => @ticket.display_id, :itil_item_id => create_change.id, :type => "changes" }
		response.request.flash.notice.should =~ /You are not allowed to access this page!/
      end

      it "should not link project" do
      	log_in(@no_edit_tkt_agent)
      	project = create_project
		post :link_project, params: { :id => itil_ticket.ticket.display_id, project_id: project['id'] }
		response.request.flash.notice.should =~ /You are not allowed to access this page!/
		log_in(@agent) # reset the login so that next timesheets spec will not fail
      end
  end
end
