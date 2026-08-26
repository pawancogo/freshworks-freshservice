require_relative '../../spec_helper'
require Rails.root.join('components/sla/spec/support/sla_policy_helper')

describe Helpdesk::TicketsController do
	include TicketHelper
  include GroupHelper
  include Catalog::ItemHelper
	include Redis::OthersRedis
	include TicketConstants
	include SlaPolicyHelper
	include Itil::ItilModuleHelper
	include OlaPoliciesTestHelper

  setup :activate_authlogic

  before do
    @account.reload
    @test_ticket = create_ticket({ :status => 2 }, create_group(@account, {:name => "Tickets"}))
    @ticket_type_field_values = @account.ticket_fields.find_by(name: "ticket_type").picklist_values
    if @ticket_type_field_values.where(:value => "Alert", :account_id => @account.id).blank?
      @ticket_type_field_values.build({:position=>3,:value=>"Alert",:account_id=>@account.id}).save!
    end
    log_in(@agent)
  end

  let(:subject) { "Ticket #{Time.now.to_f*1000}" }

  # Priority Matrix scenarios

  describe "#priority matrix is enabled" do

  	before do
			@account.reload
  		@account.priority_matrix.update_attribute(:enabled, true)
  	end

    describe "#create" do

			%w[Incident Alert].each do |ticket_type|

	     	it "should set a ticket's priority during ticket creation - #{ticket_type}" do
		        urgency = TicketConstants::URGENCY_NAMES_BY_KEY.keys.sample
		        impact = TicketConstants::IMPACT_NAMES_BY_KEY.keys.sample
		        post :create, params: build_ticket_hash(subject, ticket_type, "#{urgency}", "#{impact}")
		        current_ticket = @account.tickets.find_by(subject: subject)
		        response.should redirect_to "/helpdesk/tickets/#{current_ticket.display_id}"              
		        current_ticket.should be_an_instance_of(Helpdesk::Ticket)
		        current_ticket.priority.should eql @account.priority_matrix_values_from_cache.priority_values["#{urgency}_#{impact}"].to_i
		    end
		end
      it "should create a ticket with associated assets" do
        ci = @account.ci_types.sample.config_items.create(name: Faker::Name.name)
        urgency = TicketConstants::URGENCY_NAMES_BY_KEY.keys.sample
        impact = TicketConstants::IMPACT_NAMES_BY_KEY.keys.sample
        ticket_hash = build_ticket_hash(subject, "Incident", "#{urgency}", "#{impact}")
        ticket_hash[:associate_ci] = {name: ci.name}
        post :create, params: ticket_hash
        current_ticket = @account.tickets.find_by(subject: subject)
        response.should redirect_to "/helpdesk/tickets/#{current_ticket.display_id}"              
        current_ticket.should be_an_instance_of(Helpdesk::Ticket)
        cmdb_request = current_ticket.cmdb_requests.find_by(item_id: ci.id)
        cmdb_request.should be_an_instance_of(Cmdb::Request)
      end

      it 'should thrown asset access issue if not able to find asset' do
        urgency = TicketConstants::URGENCY_NAMES_BY_KEY.keys.sample
        impact = TicketConstants::IMPACT_NAMES_BY_KEY.keys.sample
        ticket_hash = build_ticket_hash(subject, "Incident", "#{urgency}", "#{impact}")
        ticket_hash[:associate_ci] = { name: Faker::Name.name }
        post :create, params: ticket_hash
        resp = JSON.parse(response.body)
        expect(resp['success']).to be_falsey
        expect(resp['errors']).to eq('Either you do not have access to the item or it does not exist')
      end

    end

    describe "#update" do

    	["Incident", "Alert"].each do |ticket_type|

	    	it "should update a ticket's priority during ticket updation - #{ticket_type}" do
            puts "========> Is enabled feature <============"
            puts @account.features_included?(:priority_matrix)
            ticket = create_ticket({ :status => 2 }, create_group(@account, {:name => "Tickets"}))
            subject = "Edit Ticket #{Time.now.to_f*1000}"
	    	    urgency = TicketConstants::URGENCY_NAMES_BY_KEY.keys.sample
		        impact = TicketConstants::IMPACT_NAMES_BY_KEY.key("medium")
		        put :update, params: build_ticket_hash(subject, "#{ticket_type}", "#{urgency}", "#{impact}", ticket.display_id)
		        updated_ticket = @account.tickets.find_by(subject: subject)
		        response.should redirect_to "/helpdesk/tickets/#{updated_ticket.display_id}"
            puts "==========> From cache <============"
            puts @account.priority_matrix_values_from_cache.priority_values
		        updated_ticket.priority.should eql @account.priority_matrix_values_from_cache.priority_values["#{urgency}_#{impact}"].to_i
	    	end

	    end

    	it "should not apply Priority Matrix for ticket type Service Request - Ticket updation" do
    		service_request = create_service_request
    		subject = "Edit Ticket #{Time.now.to_f*1000}"
    	    urgency = [TicketConstants::URGENCY_NAMES_BY_KEY.key("low"), TicketConstants::URGENCY_NAMES_BY_KEY.key("medium")].sample
	        impact = [TicketConstants::IMPACT_NAMES_BY_KEY.key("low"), TicketConstants::IMPACT_NAMES_BY_KEY.key("medium")].sample
	        priority = TicketConstants::PRIORITY_NAMES_BY_KEY.key("urgent")
	        put :update, params: build_ticket_hash(subject, service_request.ticket_type, "#{urgency}", "#{impact}", @test_ticket.display_id, "#{priority}")
	        updated_ticket = @account.tickets.find(@test_ticket.id)
	        response.should redirect_to "/helpdesk/tickets/#{updated_ticket.display_id}"
	        updated_ticket.should be_an_instance_of(Helpdesk::Ticket)
	        updated_ticket.priority.should eql priority
    	end

    	it "should not apply Priority Matrix for ticket type Service Request - When updating Ticket Properties" do
    		service_request = create_service_request
    		subject = "Edit Ticket #{Time.now.to_f*1000}"
    	    urgency = [TicketConstants::URGENCY_NAMES_BY_KEY.key("low"), TicketConstants::URGENCY_NAMES_BY_KEY.key("medium")].sample
	        impact = [TicketConstants::IMPACT_NAMES_BY_KEY.key("low"), TicketConstants::IMPACT_NAMES_BY_KEY.key("medium")].sample
	        priority = TicketConstants::PRIORITY_NAMES_BY_KEY.key("urgent")
	        put :update_ticket_properties, params: build_ticket_hash(subject, service_request.ticket_type, "#{urgency}", "#{impact}", @test_ticket.display_id, "#{priority}")
	        updated_ticket = @account.tickets.find(@test_ticket.id)
	        response.should redirect_to "/helpdesk/tickets/#{updated_ticket.display_id}"
	        updated_ticket.should be_an_instance_of(Helpdesk::Ticket)
	        updated_ticket.priority.should eql priority
    	end

    	it "should update a ticket's priority when updating Ticket Properties" do
        puts "========> Is enabled feature <============"
        puts @account.features_included?(:priority_matrix)
        ticket = create_ticket({ :status => 2 }, create_group(@account, {:name => "Tickets"}))
    		subject = "Edit Ticket #{Time.now.to_f*1000}"
    		urgency = TicketConstants::URGENCY_NAMES_BY_KEY.key("medium")
        impact = TicketConstants::IMPACT_NAMES_BY_KEY.key("medium")
        put :update_ticket_properties, params: build_ticket_hash(subject, ticket.ticket_type, "#{urgency}", "#{impact}", ticket.display_id)
    		updated_ticket = @account.tickets.find_by(subject: subject)
    		response.should redirect_to "/helpdesk/tickets/#{updated_ticket.display_id}"
        updated_ticket.ticket_type.should be_eql("Incident")
        puts "==========> From cache <============"
        puts @account.priority_matrix_values_from_cache.priority_values
        updated_ticket.priority.should eql @account.priority_matrix_values_from_cache.priority_values["#{urgency}_#{impact}"].to_i
    	end

    end
    
  end

  describe "#Out of Range" do

  	it "should not create ticket when Urgency and Impact values are out of range" do
        urgency = rand(10..20)
        impact = rand(10..20)
        post :create, params: build_ticket_hash(subject, "Incident", "#{urgency}", "#{impact}", nil, "10")
        expect(response).to be_successful
        response.should render_template "helpdesk/tickets/new"
        current_ticket = assigns[:item]
        current_ticket.new_record?.should be true
        current_ticket.errors.full_messages.to_sentence.should eql "Urgency should be a valid urgency and Impact should be a valid impact"
        current_ticket.should be_an_instance_of(Helpdesk::Ticket)
    end

    it "should set default Urgency and Impact values as Low when Urgency and Impact values are passed as NULL" do
    	urgency = TicketConstants::URGENCY_NAMES_BY_KEY.key("low")
    	impact = TicketConstants::IMPACT_NAMES_BY_KEY.key("low")
        post :create, params: build_ticket_hash(subject, "Incident", "", "", nil, "#{TicketConstants::PRIORITY_NAMES_BY_KEY.key("high")}")
        current_ticket = @account.tickets.find_by(subject: subject)
        response.should redirect_to "/helpdesk/tickets/#{current_ticket.display_id}"               
        current_ticket.should be_an_instance_of(Helpdesk::Ticket)
        current_ticket.urgency.should eql urgency
        current_ticket.impact.should eql impact
        current_ticket.priority.should eql @account.priority_matrix_values_from_cache.priority_values["#{urgency}_#{impact}"].to_i
    end
  end

  describe "#priority matrix is disabled" do

  	before do
			@account.reload
  		@account.priority_matrix.update_attribute(:enabled, false)
  	end

  	describe "#create" do

  		it "should not apply Priority Matrix during Ticket creation" do
	        urgency = [TicketConstants::URGENCY_NAMES_BY_KEY.key("low"), TicketConstants::URGENCY_NAMES_BY_KEY.key("medium")].sample
	        impact = [TicketConstants::IMPACT_NAMES_BY_KEY.key("low"), TicketConstants::IMPACT_NAMES_BY_KEY.key("medium")].sample
	        priority = TicketConstants::PRIORITY_NAMES_BY_KEY.key("urgent")
	        post :create, params: build_ticket_hash(subject, "Incident", "#{urgency}", "#{impact}", nil, "#{priority}")
	        current_ticket = @account.tickets.find_by(subject: subject)
	        response.should redirect_to "/helpdesk/tickets/#{current_ticket.display_id}"               
	        current_ticket.should be_an_instance_of(Helpdesk::Ticket)
	        current_ticket.priority.should eql priority
  		end

  	end

  	describe "#update" do

  		it "should not apply Priority Matrix during Ticket updation" do
    	    urgency = [TicketConstants::URGENCY_NAMES_BY_KEY.key("low"), TicketConstants::URGENCY_NAMES_BY_KEY.key("medium")].sample
	        impact = [TicketConstants::IMPACT_NAMES_BY_KEY.key("low"), TicketConstants::IMPACT_NAMES_BY_KEY.key("medium")].sample
	        priority = TicketConstants::PRIORITY_NAMES_BY_KEY.key("high")
	        put :update, params: build_ticket_hash(subject, @test_ticket.ticket_type, "#{urgency}", "#{impact}", @test_ticket.display_id, "#{priority}")
	        updated_ticket = @account.tickets.find(@test_ticket.id)
	        response.should redirect_to "/helpdesk/tickets/#{updated_ticket.display_id}"
	        updated_ticket.priority.should eql priority
  		end

  		it "should not update a ticket's priority when updating Ticket Properties" do
    		urgency = [TicketConstants::URGENCY_NAMES_BY_KEY.key("low"), TicketConstants::URGENCY_NAMES_BY_KEY.key("medium")].sample
	        impact = [TicketConstants::IMPACT_NAMES_BY_KEY.key("low"), TicketConstants::IMPACT_NAMES_BY_KEY.key("medium")].sample
	        priority = TicketConstants::PRIORITY_NAMES_BY_KEY.key("urgent")
	        put :update_ticket_properties, params: build_ticket_hash(subject, @test_ticket.ticket_type, "#{urgency}", "#{impact}", @test_ticket.display_id, "#{priority}")
    		updated_ticket = @account.tickets.find(@test_ticket.id)
    		response.should redirect_to "/helpdesk/tickets/#{updated_ticket.display_id}"
	        updated_ticket.priority.should eql priority
    	end

  	end

  end

  describe "default_category" do 

    before do
			@account.reload
        @cat_name = Faker::Lorem.characters(number: 30)
        @sub_cat_name = Faker::Lorem.characters(number: 30)
        @item_cat_name = Faker::Lorem.characters(number: 30)
    end

    it "create" do 
      ticket_hash = build_ticket_hash(subject)
      ticket_hash[:helpdesk_ticket].merge!({:category => @cat_name, :sub_category => @sub_cat_name, :item_category => @item_cat_name})
      post :create, params: ticket_hash
      @tick = @account.tickets.find_by(subject: subject)
    end

    it "update" do 
      ticket_hash = build_ticket_hash(subject)
      ticket_hash[:id] = @test_ticket.display_id
      ticket_hash[:helpdesk_ticket].merge!({ :category => @cat_name, :sub_category => @sub_cat_name, :item_category => @item_cat_name })
      put :update_ticket_properties, params: ticket_hash
      @tick = @account.tickets.find(@test_ticket.id)
    end

    after(:each) do
      @tick.category.should be_eql(@cat_name)    
      @tick.sub_category.should be_eql(@sub_cat_name)
      @tick.item_category.should be_eql(@item_cat_name)
    end
	end

  private

	def build_ticket_hash(subject , ticket_type = "Incident", urgency = "#{TicketConstants::URGENCY_NAMES_BY_KEY.key("low")}", impact = "#{TicketConstants::IMPACT_NAMES_BY_KEY.key("low")}", id = nil, priority = "#{TicketConstants::PRIORITY_NAMES_BY_KEY.key("low")}")
		ticket_hash = Hash.new
		ticket_hash[:helpdesk_ticket] = {:email => Faker::Internet.email,
	                                       :requester_id => "",
	                                       :subject => subject,
	                                       :ticket_type => ticket_type,
	                                       source: "#{TicketConstants::SOURCE_NAMES_BY_KEY.key("phone")}",
	                                       status: "#{::Ticket::TicketField::TicketStatus::OPEN}",
	                                       :urgency => urgency,
	                                       :impact => impact,
	                                       :priority => priority,
	                                       :group_id => "",
	                                       :responder_id => "",
	                                       :ticket_body_attributes => {"description_html"=>"<p>Testing</p>"},
	                                      }
        ticket_hash[:id] = id
	    ticket_hash
	end

end
