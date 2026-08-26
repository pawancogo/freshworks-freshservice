require 'spec_helper'

RSpec.describe Support::TicketsController do
	include TicketHelper
	include Ticket::TicketFieldsSpecHelper
	include GroupHelper
	include Itil::ItilModuleHelper

  setup :activate_authlogic

  before(:each) do
  	@user = create_dummy_customer
    log_in(@user)
  end

  it "should update a ticket" do
    test_subject = Faker::Lorem.sentence(word_count: 4)
    test_user = add_new_user(@account,{:active => 1})
    log_in(test_user)
    test_ticket = create_ticket({ :status => 2, :requester_id => test_user.id, :subject => Faker::Lorem.sentence(word_count: 4) })
    put :update, params: { :id => test_ticket.display_id, :helpdesk_ticket => { :subject => test_subject } }
    @account.tickets.find_by(display_id: test_ticket.display_id).subject.should be_eql(test_subject)
    response.should redirect_to support_ticket_path(test_ticket)
  end

  it "should view tickets of users in the same department" do
    test_subject = Faker::Lorem.sentence(word_count: 4)
    department = create_itil_department
    test_user1 = add_new_user(@account,{:active =>1})
    department.department_users.create!(:user_id => test_user1.id)
    test_ticket = create_ticket({ :status => 2, :requester_id => test_user1.id, :subject => test_subject }, 
                                  create_group(@account, {:name => "Tickets"}))
    test_user2 = add_new_user(@account,{:active =>1})
    department.department_users.create!(:user_id => test_user2.id)
    log_in(test_user1)
    get :index
    response.should render_template 'support/tickets/index'
    get :show, params: { :id => test_ticket.display_id }
    response.should render_template 'support/tickets/show'
    response.body.should =~ /#{test_subject}/
  end


   context 'should mark a ticket as closed' do
     before_all do
       @account.reload
			 @account.business_rules.destroy_all
			 @account.features.business_rules.destroy
     end

	    it 'success' do
	      test_subject = Faker::Lorem.sentence(word_count: 4)
	      test_user = add_new_user(@account,{:active => 1})
	      test_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, requester_id: test_user.id, subject: test_subject })
	      log_in(test_user)
	      get :show, params: { :id => test_ticket.display_id }
	      post :close, params: { :id => test_ticket.display_id }
        expect(flash[:notice]).to eql(I18n.t('ticket_close_success'))
        expect(@account.tickets.find_by(display_id: test_ticket.reload.display_id).status).to eql(::Ticket::TicketField::TicketStatus::CLOSED)
	    end

	    it 'failure' do
	      test_subject = Faker::Lorem.sentence(word_count: 4)
	      test_user = add_new_user(@account,{:active => 1})
	      test_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, requester_id: test_user.id, subject: test_subject })
	      log_in(test_user)
	      get :show, params: { :id => test_ticket.display_id }
				allow_any_instance_of(Helpdesk::Ticket).to receive(:update).with(status: ::Ticket::TicketField::TicketStatus::CLOSED).and_return(false)
	      post :close, params: { :id => test_ticket.display_id }
        expect(flash[:notice]).to eql(I18n.t('ticket_close_failure'))
        expect(@account.tickets.find_by(display_id: test_ticket.display_id).status).to eql(::Ticket::TicketField::TicketStatus::OPEN)
			end

	end

	it 'should export a ticket csv file', :sidekiq_testing_disable do
	    department = create_itil_department
    	test_user = add_new_user(@account,{:active => 1})
    	department.department_users.create!(:user_id => test_user.id)
	    open_ticket = create_ticket({ :status => 2, :requester_id => test_user.id, :subject => Faker::Lorem.sentence(word_count: 4) })
	    closed_ticket = create_ticket({ :status => 5, :requester_id => test_user.id, :subject => Faker::Lorem.sentence(word_count: 4) })
	    log_in(test_user)

	    start_date = Date.parse((Time.now - 2.day).to_s).strftime("%d %b, %Y");
	    end_date = Date.parse((Time.now).to_s).strftime("%d %b, %Y");
      queue = Sidekiq::Queue.new("module_export")
      prev_job_count = queue.size
	    post :export_csv, params: { :data_hash => "", :format => "csv", :date_filter => 30, :start_date => "#{start_date}",
	                      :end_date => "#{end_date}", :export_fields => { :display_id => "Ticket Id",
	                                                                      :subject => "Subject",
	                                                                      :description => "Description",
	                                                                      :status_name => "Status",
	                                                                      :requester_name => "Requester Name",
	                                                                      :requester_info => "Requester Email",
	                                                                      :responder_name => "Agent",
	                                                                      :created_at => "Created Time",
	                                                                      :updated_at => "Last Updated Time"
	                      } }
	    response.should redirect_to(support_tickets_path)
      queue.size.should eql prev_job_count + 1
  	end

  	it "should not allow a user to access tickets from a different department" do
	    department = create_itil_department
    	test_user1 = add_new_user(@account,{:active => 1})
    	department.department_users.create!(:user_id => test_user1.id)
	    now = (Time.now.to_f*1000).to_i
	    test_ticket = create_ticket({ :status => 2, :requester_id => test_user1.id, :subject => "#{now}" }, 
	                                  create_group(@account, {:name => "Tickets"}))
	    test_user2 = add_new_user(@account,{:active => 1})
    	department.department_users.create!(:user_id => test_user2.id)
	    log_in(test_user2)
	    get :index
	    response.body.should_not =~ /#{now}/
	    response.should render_template 'support/tickets/index'
	    get :show, params: { :id => test_ticket.display_id }
	    response.should redirect_to '/support/login'
  	end

  	it "redirect on agent show" do 
      log_in(@agent)
      test_user = add_agent(@account,{:active => 1, :role_ids => @account.role_ids})
      test_ticket = create_ticket({ :status => 2, :requester_id => test_user.id, :subject => Faker::Lorem.sentence(word_count: 4) })
      log_in(test_user)
      get :show, params: { :id => test_ticket.display_id }
      response.should redirect_to helpdesk_ticket_url
  	end

	it "verfiy user ticket permission" do 
	    department = create_itil_department
	    test_user1 = add_new_user(@account,{:active => 1})
	    test_user2 = add_new_user(@account,{:active => 1})
	    department.department_users.create!(:user_id => test_user1.id)
	    test_ticket = create_ticket({ :status => 2, :requester_id => test_user1.id, :subject => Faker::Lorem.sentence(word_count: 4) })
	    log_in(test_user2)
	    get :show, params: { :id => test_ticket.display_id }
	    response.should redirect_to support_login_url
	end

	describe "#priority matrix scenarios" do

		let(:subject) { "Ticket #{Time.now.to_f*1000}" }

		before(:each) do
			setup_requester_field
		end

		describe "#priority matrix is enabled" do

		  	before_all do
		  		set_priority_impact_urgency_edit 1
		  		@account.priority_matrix.update_attribute(:enabled, true)
		  	end

		    describe "#create" do

		     	it "should set a ticket's priority during ticket creation - Incident" do
		    	    urgency = TicketConstants::URGENCY_NAMES_BY_KEY.keys.sample
		        	impact = TicketConstants::IMPACT_NAMES_BY_KEY.keys.sample
		        	post :create, params: build_ticket_hash(subject, "#{urgency}", "#{impact}")
			        current_ticket = @account.tickets.find_by(subject: subject)
			        response.should redirect_to "/support/tickets/#{current_ticket.display_id}"                             
			        current_ticket.should be_an_instance_of(Helpdesk::Ticket)
			        current_ticket.priority.should eql @account.priority_matrix_values_from_cache.priority_values["#{urgency}_#{impact}"].to_i
			    end

		    end
	    
	  	end

	  	 describe "#Non editable fields" do
            before_all do
                set_priority_impact_urgency_edit 0
                @account.priority_matrix.update_attribute(:enabled, false)
            end
            it "should redirect to ticket details page after creation of ticket with default urgency,priority and impact value when Urgency,priority and Impact values are non editable" do
                urgency = TicketConstants::URGENCY_NAMES_BY_KEY.key("high")
                impact = TicketConstants::IMPACT_NAMES_BY_KEY.key("high")
                priority = TicketConstants::PRIORITY_NAMES_BY_KEY.key("high")
                post :create, params: build_ticket_hash(subject, "#{urgency}", "#{impact}", "#{priority}")
                current_ticket = @account.tickets.find_by(subject: subject)
                response.body.should be_eql "<html><body>You are being <a href=\"#{support_ticket_url(current_ticket)}\">redirected</a>.</body></html>"
                current_ticket.urgency.should_not eql urgency
                current_ticket.impact.should_not eql impact
                current_ticket.priority.should_not eql priority
            end
        end

	  	describe "#Out of Range" do

	  		before_all do
                set_priority_impact_urgency_edit
                @account.priority_matrix.update_attribute(:enabled, true)
            end

		  	it "should not create ticket when Urgency and Impact values are out of range" do
		        urgency = rand(10..20)
		        impact = rand(10..20)
		        post :create, params: build_ticket_hash(subject, "#{urgency}", "#{impact}", "10")
		        expect(response).to be_successful
		        response.should render_template "support/tickets/new"
		        current_ticket = assigns[:ticket]
		        current_ticket.new_record?.should be true
		        current_ticket.errors.full_messages.to_sentence.should eql "Urgency should be a valid urgency and Impact should be a valid impact"
		    end

		    it "should set default Urgency and Impact values as Low when Urgency and Impact values are passed as NULL" do
		    	urgency = TicketConstants::URGENCY_NAMES_BY_KEY.key("low")
		    	impact = TicketConstants::IMPACT_NAMES_BY_KEY.key("low")
		        post :create, params: build_ticket_hash(subject, "", "", "#{TicketConstants::PRIORITY_NAMES_BY_KEY.key("high")}")
		        current_ticket = @account.tickets.find_by(subject: subject)
		        response.should redirect_to "/support/tickets/#{current_ticket.display_id}"               
		        current_ticket.should be_an_instance_of(Helpdesk::Ticket)
		        current_ticket.urgency.should eql urgency
		        current_ticket.impact.should eql impact
		        current_ticket.priority.should eql @account.priority_matrix_values_from_cache.priority_values["#{urgency}_#{impact}"].to_i
		    end

		end

	 	describe "#priority matrix is disabled" do

		  	before_all do
		  		@account.priority_matrix.update_attribute(:enabled, false)
		  		set_priority_impact_urgency_edit 1
		  	end

		  	describe "#create" do

		  		it "should not apply Priority Matrix during Ticket creation" do
	      			urgency = [TicketConstants::URGENCY_NAMES_BY_KEY.key("low"), TicketConstants::URGENCY_NAMES_BY_KEY.key("medium")].sample
	        		impact = [TicketConstants::IMPACT_NAMES_BY_KEY.key("low"), TicketConstants::IMPACT_NAMES_BY_KEY.key("medium")].sample
	        		priority = TicketConstants::PRIORITY_NAMES_BY_KEY.key("urgent")
	        		post :create, params: build_ticket_hash(subject, "#{urgency}", "#{impact}", "#{priority}")
			        current_ticket = @account.tickets.find_by(subject: subject)
			        response.should redirect_to "/support/tickets/#{current_ticket.display_id}"                                            
			        current_ticket.should be_an_instance_of(Helpdesk::Ticket)
			        current_ticket.priority.should eql priority
		  		end
		  	end
	 	end

	 	private

		 def setup_requester_field
			@requester_field = @account.ticket_fields.find_by(field_type: :default_requester)
			@requester_field.field_options = { 'portalcc' => true, 'portalcc_to' => 'all' }
			@requester_field.save!
		end

	 	def set_priority_impact_urgency_edit (editable = 1)
            urgency = Helpdesk::TicketField.where("name = 'urgency'")
            urgency[0]["visible_in_portal"] = editable
            urgency[0]["editable_in_portal"] = editable
            urgency[0].save
            priority = Helpdesk::TicketField.where("name = 'priority'")
            priority[0]["visible_in_portal"] = editable
            priority[0]["editable_in_portal"] = editable
            priority[0].save
            impact = Helpdesk::TicketField.where("name = 'impact'")
            impact[0]["visible_in_portal"] = editable
            impact[0]["editable_in_portal"] = editable
            impact[0].save
        end

		def build_ticket_hash(subject, urgency = "#{TicketConstants::URGENCY_NAMES_BY_KEY.key("low")}", impact = "#{TicketConstants::IMPACT_NAMES_BY_KEY.key("low")}", priority = "#{TicketConstants::PRIORITY_NAMES_BY_KEY.key("low")}")
			ticket_hash = Hash.new
		    ticket_hash[:helpdesk_ticket] = {:email => Faker::Internet.email,
			                                           :subject => subject,
			                                           :urgency => urgency,
			                                           :impact => impact,
			                                           :priority => priority,
			                                           :ticket_body_attributes => {"description_html"=>"<p>Testing</p>"}
			                                          }
            ticket_hash[:cc_emails] = "superman@marvel.com,avengers@marvel.com"
			ticket_hash[:meta] = {  :user_agent => "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_7_5) AppleWebKit/537.36 
		                                            (KHTML, like Gecko) Chrome/32.0.1700.107 Safari/537.36", 
		                      		:referrer => ""}
		    ticket_hash
		end
	end
end
