require 'spec_helper'
require_relative Ticket::Engine.root.join('spec/helpers/ticket/archival_helper.rb')

describe Support::TicketsController do
  include TicketHelper
  include RolesHelper
  include MobileHelper
  include GroupHelper
  include ConfigHelper
  include NoteHelper
  include APIAuthHelper
  include Itil::ItilModuleHelper
  include Catalog::ItemHelper
  include WorkspaceHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include WorkspacesHelper
  include Itil::ApprovalHelper
  include ::Ticket::ArchivalHelper
  include Ticket::TicketFieldsTestHelper
  include Itil::ApprovalsMicroserviceHelper
  include ClientHelper
  include ControllerTestHelper

  setup :activate_authlogic

  before_all do
    @account = Account.fetch_by_id(@account.id)
    @account.make_current
    @user = create_dummy_customer
    @group = @account.groups.first
    @group_role = create_ticket_group_role
    group_role_arr = [{ role_id: @group_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
    @group_agent = add_test_agent(@account, {user_roles_attributes: group_role_arr, group_id: @group.id})
    @restricted_role = create_ticket_restricted_role
    restricted_role_arr = [{ role_id: @restricted_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] }]
    @restricted_agent = add_test_agent(@account, {user_roles_attributes: restricted_role_arr})
    @open_status = ::Ticket::TicketField::TicketStatus::OPEN
    @closed_status = ::Ticket::TicketField::TicketStatus::CLOSED
    @resolved_status = ::Ticket::TicketField::TicketStatus::RESOLVED
    @requester_field = @account.ticket_fields.find_by(field_type: :default_requester)
    @requester_field.field_options = { 'portalcc' => true, 'portalcc_to' => 'all' }
    @requester_field.save!
  end

  before(:each) do
    log_in(@user)
  end

  it "should render new support ticket page" do
    get :new
    response.should render_template 'support/tickets/new'
  end

  it "should display the ticket in support portal if he is a  group ticket_permission agent" do
      ticket = create_ticket({requester_id: @group_agent.id})
      log_in(@group_agent)
      get :show, params: { :id => ticket.display_id }
      response.should render_template 'support/tickets/show'
      response.body.should =~ /#{ticket.subject}/
  end

  it "should redirect to helpdesk portal if he is a group ticket_permission agent and if ticket is assigned to him" do
      ticket = create_ticket({requester_id: @group_agent.id, responder_id: @group_agent.id})
      log_in(@group_agent)
      get :show, params: { :id => ticket.display_id }
      response.body.should =~ /redirected/
  end

  it "should redirect to helpdesk portal if he is a group ticket_permission agent and if ticket is assigned to his group" do
      ticket = create_ticket({requester_id: @group_agent.id}, @group)
      log_in(@group_agent)
      get :show, params: { :id => ticket.display_id }
      response.should render_template 'support/tickets/show'
      response.body.should =~ /#{ticket.subject}/
  end

  it "should display the ticket in support portal if he is a  restricted ticket_permission agent" do
      ticket = create_ticket({requester_id: @restricted_agent.id})
      log_in(@restricted_agent)
      get :show, params: { :id => ticket.display_id }
      response.should render_template 'support/tickets/show'
      response.body.should =~ /#{ticket.subject}/
  end

  it "should redirect to helpdesk portal if he is a group ticket_permission agent and if ticket is assigned to him" do
      ticket = create_ticket({ requester_id: @restricted_agent.id, responder_id: @restricted_agent.id })
      log_in(@restricted_agent)
      get :show, params: { :id => ticket.display_id }
      response.body.should =~ /redirected/
  end

  it "should redirect to access denied if he does not have the access to the ticket" do
      ticket = create_ticket({ requester_id: @restricted_agent.id})
      log_in(@group_agent)
      get :show, params: { :id => ticket.display_id }
     response.body.should be_eql("<html><body>You are being <a href=\"#{support_login_url}\">redirected</a>.</body></html>")
  end

  it 'redirects to access denied if the ticket is not visible' do
    ticket = double('Ticket', display_id: 1, requester_id: @group_agent.id, deleted: true).as_null_object
    allow(Helpdesk::Ticket).to receive_message_chain(:from_non_archived_workspaces, :from_portal_workspaces, :includes, :find_by).and_return(ticket)
    allow(controller).to receive(:verify_ticket_permission)
    allow(controller).to receive(:check_user_permission)
    log_in(@group_agent)
    get :show, params: { id: ticket.display_id }
    response.body.should be_eql("<html><body>You are being <a href=\"#{support_login_url}\">redirected</a>.</body></html>")
  end

  it 'displays the details in tickets page if it is a normal ticket' do
    ticket = double('Ticket', requester_id: @group_agent.id, subject: Faker::Lorem.sentence(word_count: 4), display_id: 1, deleted: false, spam: false).as_null_object
    allow(Helpdesk::Ticket).to receive_message_chain(:from_non_archived_workspaces, :from_portal_workspaces, :includes, :find_by).and_return(ticket)
    allow(controller).to receive(:verify_ticket_permission)
    allow(controller).to receive(:check_user_permission)
    log_in(@group_agent)
    allow_any_instance_of(Helpdesk::Ticket).to receive(:onboarding?).and_return(false)
    get :show, params: { id: ticket.display_id }
    expect(response.status).to be(200)
    expect(response.body).to include(ticket.subject)
  end

  it 'displays the details in onboarding portal if it is an onboarding ticket' do
    ticket = double('Ticket', requester_id: @group_agent.id, subject: Faker::Lorem.sentence(word_count: 4), display_id: 1, deleted: false, spam: false).as_null_object
    allow(Helpdesk::Ticket).to receive_message_chain(:from_non_archived_workspaces, :from_portal_workspaces, :includes, :find_by).and_return(ticket)
    allow(controller).to receive(:verify_ticket_permission)
    allow(controller).to receive(:check_user_permission)
    log_in(@group_agent)
    allow_any_instance_of(Helpdesk::Ticket).to receive(:onboarding?).and_return(true)
    get :show, params: { id: ticket.display_id }
    expect(response.status).to be(200)
    expect(response.body).to include(ticket.subject)
  end

  it 'does not show the flash message if update is not succeeded' do
    test_subject = Faker::Lorem.sentence(word_count: 4)
    ticket = double('Ticket', requester_id: @group_agent.id, subject: Faker::Lorem.sentence(word_count: 4), display_id: 1, deleted: false, spam: false,
      update_ticket_attributes: false).as_null_object
    allow(BusinessRules::Executor).to receive(:const_get).and_return(ticket)
    allow(Helpdesk::Ticket).to receive_message_chain(:from_non_archived_workspaces, :from_portal_workspaces, :includes, :find_by).and_return(ticket)
    allow(controller).to receive(:verify_ticket_permission)
    allow(controller).to receive(:check_user_permission)
    allow(controller).to receive(:validate_business_rules)
    log_in(@group_agent)
    put :update, params: { id: ticket.display_id, helpdesk_ticket: { subject: test_subject } }, format: :html
    expect(flash[:notice]).to be(nil)
    expect(response).not_to redirect_to(support_ticket_path(ticket))
  end

  it 'shows the flash message and redirects if update succeeds' do
    test_subject = Faker::Lorem.sentence(word_count: 4)
    ticket = double('Ticket', requester_id: @group_agent.id, subject: Faker::Lorem.sentence(word_count: 4), display_id: 1, deleted: false, spam: false,
      update_ticket_attributes: true).as_null_object
    allow(BusinessRules::Executor).to receive(:const_get).and_return(ticket)
    allow(Helpdesk::Ticket).to receive_message_chain(:from_non_archived_workspaces, :from_portal_workspaces, :includes, :find_by).and_return(ticket)
    allow(controller).to receive(:verify_ticket_permission)
    allow(controller).to receive(:check_user_permission)
    allow(controller).to receive(:validate_business_rules)
    log_in(@group_agent)
    put :update, params: { id: ticket.display_id, helpdesk_ticket: { subject: test_subject } }, format: :html
    expect(flash[:notice]).to eq(I18n.t('flash.general.update.success', human_name: CustomTranslate.module_name_or_self('ticket'.humanize.downcase)))
    expect(response).to redirect_to(support_ticket_path(ticket))
  end

  describe '#show' do
    context 'when approval is rejected' do
      context 'when approval remark is not present' do
        it 'loads with empty remark' do
          service_request = create_ticket({requester_id: @user.id, ticket_type: 'Service Request'})
          category = create_service_category
          item = create_service_item(category.id)
          req_item = create_catalog_requested_item(service_request.id, item.id, 1)
          log_in(service_request.requester)
          approval = create_service_request_approval({approvable: service_request, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]})
          time = Time.zone.at(Time.now.getlocal).iso8601
          user_id = { delegatee_id: 28 }
          remark_data = [[1, nil, time.to_i, user_id]]
          approval.remark = remark_data
          approval.save
          get :show, params: { id: service_request.display_id }
          expect(response.body).to include('sr-item-approval-details')
        ensure
          service_request.destroy!
          req_item.destroy!
        end
      end
      context 'when approval remark is present' do
        it 'loads with actual remark' do
          service_request = create_ticket({requester_id: @user.id, ticket_type: 'Service Request'})
          category = create_service_category
          item = create_service_item(category.id)
          req_item = create_catalog_requested_item(service_request.id, item.id, 1)
          log_in(service_request.requester)
          approval = create_service_request_approval({approvable: service_request, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]})
          time = Time.zone.at(Time.now.getlocal).iso8601
          content = Faker::Lorem.paragraph
          user_id = { delegatee_id: 28 }
          remark_data = [[1, content, time.to_i, user_id]]
          approval.remark = remark_data
          approval.save
          get :show, params: { id: service_request.display_id }
          expect(response.body).to include('sr-item-approval-details')
        ensure
          service_request.destroy!
          req_item.destroy!
        end
      end
    end
  end

  describe "Archived Ticket" do
    before(:each) do
      log_in(@user)
    end

    it "should render approvals for archived tickets" do
      test_tkt = create_ticket({requester_id: @user.id, ticket_type: "Service Request", status: 5})
      approval = create_service_request_approval({approvable: test_tkt, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]})
      Sidekiq::Testing.inline! do
        stub_archived_lego_record(test_tkt.id)
        get :get_approver_details, params: { id: test_tkt.display_id, child_id: test_tkt.id }
        response.body.should =~ /#{approval.remark[0][1][0..9]}/
        expect(response).to have_http_status(:ok)
      end
    end

    it "should render archived tickets" do
      Sidekiq::Testing.inline! do
        test_tkt = create_ticket({requester_id: @user.id, ticket_type: "Service Request", status: 5})
        create_service_request_approval({approvable: test_tkt, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]})
        stub_archived_lego_record(test_tkt.id)
        get :show, params: { id: test_tkt.display_id }
        expect(response).to have_http_status(:ok)
      end
    end

    it "should display archived ticket" do
      Sidekiq::Testing.inline! do
        tkt = create_ticket({ status: 5, requester_id: @user.id, subject: Faker::Lorem.sentence(word_count: 4) })
        get :show, params: { id: tkt.display_id }
        stub_archived_lego_record(tkt.id)
        expect(response).to be_successful
      end
    end

    it 'should fetch archived details for nmobile format' do
      allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
      allow_any_instance_of(Support::TicketsController).to receive(:is_native_mobile?).and_return(true)
      Sidekiq::Testing.inline! do
        ticket = create_ticket({ status: 5, requester_id: @user.id, subject: Faker::Lorem.sentence(word_count: 4) })
        get :show, params: { id: ticket.display_id }, format: :nmobile
        expect(response).to be_successful
        expect(JSON.parse(response.body)['helpdesk_ticket']['archived']).to be_eql(false)
      end
    end
  end

  context "Mobile API" do
    before(:each) do
      api_login
      @request.env['HTTP_AUTHORIZATION'] =  ActionController::HttpAuthentication::Basic.encode_credentials(@user.mobile_auth_token,"X")
    end

    before_all do
      @open_ticket = create_ticket({ requester_id: @user.id, subject: Faker::Lorem.sentence(word_count: 4) })
      @open_ticket2 = create_ticket({ requester_id: @user.id, subject: Faker::Lorem.sentence(word_count: 4) })
      @closed_ticket = create_ticket({ status: @closed_status, requester_id: @user.id, subject: Faker::Lorem.sentence(word_count: 4) })
      @service_request = create_ticket({requester_id: @user.id, ticket_type: "Service Request"})
    end

    it "should update a ticket" do
      test_subject = Faker::Lorem.sentence(word_count: 4)
      put :update, params: { :id => @open_ticket.display_id, :helpdesk_ticket => { :subject => test_subject } }
      @account.tickets.find_by(display_id: @open_ticket.display_id).subject.should be_eql(test_subject)
    end

    it "should respond with incident json #show" do
      get :show, params: { id: @open_ticket.display_id }
      (JSON.parse(response.body).keys & APIHelper::TICKET_INDEX_KEYS).should be_eql APIHelper::TICKET_INDEX_KEYS
    end

    it "should respond with Service Request json #show" do
      category = create_service_category
      item = create_service_item(category.id)
      req_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      get :show, params: { id: @service_request.display_id }
      sr_keys = APIHelper::TICKET_INDEX_KEYS+["requested_items"]
      (JSON.parse(response.body).keys & sr_keys).should be_eql sr_keys
    end

    it "should filter only closed tickets in list view" do
      get :filter, params: { :wf_filter => "resolved_or_closed", :wf_order => "status", :wf_order_type => "asc" }
      JSON.parse(response.body)["ticket"].each do |ticket|
       [@closed_status, @resolved_status].include?(ticket["status"]).should be_truthy
      end
    end

    context "esm_enhancements_enabled" do

      it "should filter only closed tickets in list view" do

        get :filter, params: { wf_filter: "resolved_or_closed", wf_order: "status", wf_order_type: "asc" }
        JSON.parse(response.body)["ticket"].each do |ticket|
        [@closed_status, @resolved_status].include?(ticket["status"]).should be_truthy
        end
      end
    end

    it "should mark a ticket as closed - success" do
      post :close, params: { :id => @open_ticket.display_id }
      @account.tickets.find_by(display_id: @open_ticket.display_id).status.should be_eql(@closed_status)
    end

    it "should mark a ticket as closed - failure" do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:update).with(status: @closed_status).and_return(false)
      post :close, params: { :id => @open_ticket2.display_id }
      @account.tickets.find_by(display_id: @open_ticket2.display_id).status.should be_eql(@open_status)
    end

    it "should not create a new ticket for invalid requester with format json" do
      log_in(@user)
      allow_any_instance_of(Support::TicketsController).to receive(:can_create_ticket?).and_return(false)
        now = (Time.now.to_f*1000).to_i
        post :create, params: { :helpdesk_ticket => {
                                         :requester_id => @user.id,
                                         :subject => "New Ticket #{now}",
                                         :source => "3",
                                         :status => "2",
                                         :priority => "1",
                                         :group_id => "",
                                         :responder_id => "",
                                         :ticket_body_attributes => {"description_html"=>"<p>Testing</p>"}
                                        } }
       expect(response.body).to include(I18n.t("helpdesk.tickets.views.invalid_requester"))
    end

    it "should respond with incident json with note added #show" do
      create_note({source: 1,
                   ticket_id: @open_ticket.id,
                   created_at: @open_ticket.created_at,
                   user_id: @user.id,
                   body_html:"<div style=\"font-size: 14px; font-family: -apple-system, BlinkMacSystemFont, &quot;Segoe UI&quot;, Roboto, &quot;Helvetica Neue&quot;, Arial, sans-serif;\"><p>sadefdsfesdf</p>\n</div>"})
      get :show, params: { id: @open_ticket.display_id }
      (JSON.parse(response.body).keys & APIHelper::TICKET_INDEX_KEYS).should be_eql APIHelper::TICKET_INDEX_KEYS
    end

  end

  it "should not create a new ticket for invalid requester" do
    log_in(@user)
    allow_any_instance_of(Support::TicketsController).to receive(:can_create_ticket?).and_return(false)
      now = (Time.now.to_f*1000).to_i
      post :create, params: { :helpdesk_ticket => {
                                       :requester_id => @user.id,
                                       :subject => "New Ticket #{now}",
                                       :source => "3",
                                       :status => "2",
                                       :priority => "1",
                                       :group_id => "",
                                       :responder_id => "",
                                       :ticket_body_attributes => {"description_html"=>"<p>Testing</p>"}
                                      } }
     expect(response).to render_template('support/tickets/new')
  end

  it "should call view tab" do
      @open_ticket = create_ticket({ requester_id: @user.id, subject: Faker::Lorem.sentence(word_count: 4) })
      @tab_type = 'requested_items'
      get :view_tab, params: { :tab_type => @tab_type, :id => @open_ticket.display_id }
      expect(response).to render_template("itil/shared/tabs/_view_#{@tab_type}")
  end

  it "should redirect to support tickets page if a ticket is created by a group access agent " do
      log_in(@group_agent)
      now = (Time.now.to_f*1000).to_i
      post :create, params: { :helpdesk_ticket => {
                                       :requester_id => @group_agent.id,
                                       :subject => "New Ticket #{now}",
                                       :source => "3",
                                       :status => "2",
                                       :priority => "1",
                                       :group_id => "",
                                       :responder_id => "",
                                       :ticket_body_attributes => {"description_html"=>"<p>Testing</p>"}
                                      } }
     response.body.should be_eql("<html><body>You are being <a href=\"#{support_ticket_url(@account.tickets.find_by(subject: "New Ticket #{now}"))}\">redirected</a>.</body></html>")
    end

  it "should not create a new ticket when captcha failed or save_ticket returns false" do
    test_subject = Faker::Lorem.sentence(word_count: 4)
    allow_any_instance_of(Helpdesk::Ticket).to receive(:save_ticket).and_return(false)
    post :create, params: { helpdesk_ticket: { email: Faker::Internet.email,
                                          subject: test_subject,
                                          ticket_body_attributes: { description_html: '<p>Testing ticket creation</p>'}
                                        },
                    meta: { user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_7_5) AppleWebKit/537.36\
                                              (KHTML, like Gecko) Chrome/32.0.1700.107 Safari/537.36",
                              referrer: ''}}
    @account.tickets.find_by(subject: test_subject).should_not be_an_instance_of(Helpdesk::Ticket)
  end

  it "should create a new ticket" do
    test_subject = Faker::Lorem.sentence(word_count: 4)
    post :create, params: { helpdesk_ticket: { email: Faker::Internet.email,
                                          subject: test_subject,
                                          ticket_body_attributes: { description_html: '<p>Testing</p>'}
                                        },
                    meta: { user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_7_5) AppleWebKit/537.36\
                                              (KHTML, like Gecko) Chrome/32.0.1700.107 Safari/537.36",
                              referrer: ''}}
    @account.tickets.find_by(subject: test_subject).should be_an_instance_of(Helpdesk::Ticket)
  end

  it 'should create a new ticket with custom date field' do
    test_subject = Faker::Lorem.sentence(word_count: 4)
    date_only_field = create_custom_field('test_tkt_custom_dateonly_field', 'date', { date_only: true })
    post :create, params: { helpdesk_ticket: { email: Faker::Internet.email,
                                          subject: test_subject,
                                          ticket_body_attributes: { description_html: '<p>Testing</p>' },
                                          custom_field: { "#{date_only_field.name}_date" => Time.zone.now.strftime('%Y-%m-%d')}
                                        },
                    meta: { user_agent: '',
                               referrer: ''}}
    tkt = @account.tickets.find_by(subject: test_subject)
    expect(tkt.custom_field['test_tkt_custom_dateonly_field_1']).to_not(be_nil)
  ensure
    date_only_field&.destroy
  end

  it "should create a new ticket with cc_emails" do
    test_subject = Faker::Lorem.sentence(word_count: 4)
    post :create, params: { helpdesk_ticket: { email: 'rachel@freshdesk.com',
                                          subject: test_subject,
                                          ticket_body_attributes: { description_html: '<p>Testing</p>'}
                                        },
                    cc_emails: 'superman@marvel.com,avengers@marvel.com',
                    meta: { user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_7_5) AppleWebKit/537.36
                                              (KHTML, like Gecko) Chrome/32.0.1700.107 Safari/537.36",
                                referrer: ''}}
    ticket = @account.tickets.find_by(subject: test_subject)
    ticket.cc_email_hash[:cc_emails].should eql ticket.cc_email_hash[:reply_cc]
  end

  it "should affect reply_cc when adding/removing ticket cc_emails" do
    test_subject = Faker::Lorem.sentence(word_count: 4)
    post :create, params: { helpdesk_ticket: { email: @user.email,
                                          subject: test_subject,
                                          ticket_body_attributes: { description_html: '<p>Testing</p>'}
                                        },
                    cc_emails: 'superman@marvel.com,avengers@marvel.com, batman@gothamcity.com',
                    meta: { user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_7_5) AppleWebKit/537.36
                                              (KHTML, like Gecko) Chrome/32.0.1700.107 Safari/537.36",
                                referrer: ''}}
    ticket = @account.tickets.find_by(subject: test_subject)
    ticket.cc_email_hash[:reply_cc] = ["superman@marvel.com", "batman@gothamcity.com"]
    ticket.update_attribute(:cc_email, ticket.cc_email_hash)
    put :add_people, params: { helpdesk_ticket: { cc_email: { cc_emails: 'avengers@marvel.com, batman@gothamcity.com, roadrunner@looneytoons.com'}
                                            },
                        id: ticket.display_id
                      }
    ticket.reload
    (["avengers@marvel.com"," batman@gothamcity.com"," roadrunner@looneytoons.com"] - ticket.cc_email_hash[:cc_emails]).empty?.should be_truthy
  end

  def add_people_response(added_emails = nil, removed_emails = nil)
    message = []
    message << I18n.t('portal.added_emails_to_watchers', added_emails: added_emails) if added_emails
    message << I18n.t('portal.removed_emails_from_watchers', removed_emails: removed_emails) if removed_emails
    message.join(' ')
  end

  it "should display flash message accordingly for adding and removing ticket cc_emails" do
    test_subject = Faker::Lorem.sentence(word_count: 4)
    mail1 = Faker::Internet.email
    mail2 = Faker::Internet.email
    mail3 = Faker::Internet.email
    post :create, params: { helpdesk_ticket: { email: @user.email,
                                          subject: test_subject,
                                          ticket_body_attributes: { description_html: "<p>Testing</p>"}
                                        },
                    cc_emails: "#{mail1},#{mail2}",
                    meta: { user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_7_5) AppleWebKit/537.36
                                              (KHTML, like Gecko) Chrome/32.0.1700.107 Safari/537.36",
                               referrer: "" } }
    ticket = @account.tickets.find_by(subject: test_subject)
    put :add_people, params: { helpdesk_ticket: { cc_email: { cc_emails: mail3 }
                                            },
                        id: ticket.display_id
                      }
    ticket.reload
    expect(flash[:notice]).to include(add_people_response(1, 2))
    expect(ticket.cc_email[:cc_emails]).to be_eql([mail3])
  end

  it "should display flash message accordingly for adding ticket cc_emails" do
    test_subject = Faker::Lorem.sentence(word_count: 4)
    mail1 = Faker::Internet.email
    mail2 = Faker::Internet.email
    mail3 = Faker::Internet.email
    post :create, params: { helpdesk_ticket: { email: @user.email,
                                          subject: test_subject,
                                          ticket_body_attributes: { description_html: "<p>Testing</p>"}
                                        },
                    cc_emails: "#{mail1},#{mail2}",
                    meta: { user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_7_5) AppleWebKit/537.36
                                              (KHTML, like Gecko) Chrome/32.0.1700.107 Safari/537.36",
                               referrer: "" } }
    ticket = @account.tickets.find_by(subject: test_subject)
    put :add_people, params: { helpdesk_ticket: { cc_email: { cc_emails: "#{mail1},#{mail2},#{mail3}" }
                                            },
                        id: ticket.display_id
                      }
    ticket.reload
    expect(flash[:notice]).to include(add_people_response(1))
    expect(ticket.cc_email[:cc_emails]).to be_eql([mail1, mail2, mail3])
  end

  it "should display flash message accordingly for removing ticket cc_emails" do
    test_subject = Faker::Lorem.sentence(word_count: 4)
    mail1 = Faker::Internet.email
    mail2 = Faker::Internet.email
    post :create, params: { helpdesk_ticket: { email: @user.email,
                                          subject: test_subject,
                                          ticket_body_attributes: { description_html: "<p>Testing</p>"}
                                        },
                    cc_emails: "#{mail1},#{mail2}",
                    meta: { user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_7_5) AppleWebKit/537.36
                                              (KHTML, like Gecko) Chrome/32.0.1700.107 Safari/537.36",
                               referrer: "" } }
    ticket = @account.tickets.find_by(subject: test_subject)
    put :add_people, params: { helpdesk_ticket: { cc_email: { cc_emails: mail1 }
                                            },
                        id: ticket.display_id
                      }
    ticket.reload
    expect(flash[:notice]).to include(add_people_response(nil, 1))
    expect(ticket.cc_email[:cc_emails]).to be_eql([mail1])
  end
  it "should flash error when cc emails length is more than MAX_EMAIL_COUNT" do
    test_subject = Faker::Lorem.sentence(word_count: 4)
    post :create, params: { helpdesk_ticket: { email: @user.email,
                                          subject: test_subject,
                                          ticket_body_attributes: { description_html: "<p>Testing</p>"}
                                        },
                    cc_emails: 'superman@marvel.com,avengers@marvel.com, batman@gothamcity.com',
                    meta: { user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_7_5) AppleWebKit/537.36
                                              (KHTML, like Gecko) Chrome/32.0.1700.107 Safari/537.36",
                              referrer: ''}}
    ticket = @account.tickets.find_by(subject: test_subject)
    ticket.cc_email_hash[:reply_cc] = ["superman@marvel.com", "batman@gothamcity.com"]
    ticket.update_attribute(:cc_email, ticket.cc_email_hash)
    put :add_people, params: { :helpdesk_ticket => { :cc_email => { :cc_emails => ( "\"avengers@marvel.com\"," * (TicketConstants::MAX_EMAIL_COUNT+1) + "\"avengers@marvel.com")}
                                            },
                        :id =>ticket.display_id
                      }
    flash[:error].should be_eql("You can add upto #{TicketConstants::MAX_EMAIL_COUNT} CC emails")
  end

  it "should block ticket creation if invalid email is used to create the ticket" do
    test_subject = Faker::Lorem.sentence(word_count: 4)
    post :create, params: { helpdesk_ticket: { email: '',
                                          subject: test_subject,
                                          ticket_body_attributes: { description_html: '<p>Testing</p>'}
                                        },
                    meta: { user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_7_5) AppleWebKit/537.36\
                                              (KHTML, like Gecko) Chrome/32.0.1700.107 Safari/537.36",
                                referrer: ''}
                 }

    response.should render_template 'support/tickets/new'
    @account.tickets.find_by(subject: test_subject).should be_nil
  end

  it "should return from fetch_params if description_html is not available" do
    test_invalid_params = Faker::Lorem.sentence(word_count: 4)
    allow_any_instance_of(Support::TicketsController).to receive(:create_the_ticket).and_return(false)
    post :create, params: { helpdesk_ticket: { email: "",
                                       subject: test_invalid_params,
                                       ticket_attributes: { }
                                     },
                    meta: { user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_7_5) AppleWebKit/537.36\
                                              (KHTML, like Gecko) Chrome/32.0.1700.107 Safari/537.36",
                            referrer: "" }
                 }
    @account.tickets.find_by(subject: test_invalid_params).should be_nil
  end

  it "should block ticket creation if description_html encode is not supporting UTF-8" do
    test_subject = Faker::Lorem.sentence(word_count: 4)
    allow_any_instance_of(Support::TicketsController).to receive(:create_the_ticket).and_return(false)
    
    expect {
      post :create, params: { helpdesk_ticket: { email: "",
                                     subject: test_subject,
                                     ticket_body_attributes: { description_html: "<p>1\u0000\xC0\xA7\xC0\xA2%2527%2522</p>" }
                                   },
                  meta: { user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_7_5) AppleWebKit/537.36\
                                            (KHTML, like Gecko) Chrome/32.0.1700.107 Safari/537.36",
                          referrer: "" }
               }
    }.to raise_error(ActionController::BadRequest)
  end

  it "should block ticket creation if invalid email is used to create the ticket for mobile login" do
    test_subject = Faker::Lorem.sentence(word_count: 4)
    api_login
    post :create, params: { helpdesk_ticket: { email: '',
                                          subject: test_subject,
                                          ticket_body_attributes: { description_html: '<p>Testing</p>'}
                                        },
                    meta: { user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_7_5) AppleWebKit/537.36\
                                              (KHTML, like Gecko) Chrome/32.0.1700.107 Safari/537.36",
                               referrer: ''}
                 }

    result = JSON.parse(response.body)
    result["failure"].should be true
    @account.tickets.find_by(subject: test_subject).should be_nil
  end

  it "should create a new ticket with format - JSON" do
    test_subject = Faker::Lorem.sentence(word_count: 4)
    post :create, params: { helpdesk_ticket: { email: Faker::Internet.email,
                                          subject: test_subject,
                                          ticket_body_attributes: { description_html: '<p>Testing</p>'}
                                        },
                    meta: { user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_7_5) AppleWebKit/537.36\
                                              (KHTML, like Gecko) Chrome/32.0.1700.107 Safari/537.36",
                               referrer: ''}, format: 'json'
                 }
    result = JSON.parse(response.body)
    result["success"].should be true
    @account.tickets.find_by(subject: test_subject).should be_an_instance_of(Helpdesk::Ticket)
  end

  it "should mark a ticket as closed" do
    test_subject = Faker::Lorem.sentence(word_count: 4)
    test_user = FactoryBot.build(:user, account: @account, email: Faker::Internet.email,
                                  user_role: SpecConstants::CUSTOM_ROLE)
    test_user.save
    test_ticket = create_ticket({ :status => 2, :requester_id => test_user.id, :subject => test_subject })
    log_in(test_user)
    get :show, params: { :id => test_ticket.display_id }
    post :close, params: { :id => test_ticket.display_id }
    test_ticket.reload
    @account.tickets.find_by(display_id: test_ticket.display_id).status.should be_eql(5)
  end

  it "should fail marking a ticket as closed - format html" do
    allow_any_instance_of(Helpdesk::Ticket).to receive(:update).with(status: @closed_status).and_return(false)
      @open_ticket2 = create_ticket({ requester_id: @user.id, subject: Faker::Lorem.sentence(word_count: 4) })
      post :close, params: { :id => @open_ticket2.display_id }, :format => 'html'
      @account.tickets.find_by(display_id: @open_ticket2.display_id).status.should be_eql(@open_status)
  end

  it "should add emails that need to be copied when a notification for ticket is sent" do
    test_subject = Faker::Lorem.sentence(word_count: 4)
    test_user = add_new_user(@account,{:active => 1})
    test_cc_email1 = Faker::Internet.email
    test_cc_email2 = Faker::Internet.email
    cc_email_arr = [test_cc_email1, test_cc_email2]
    test_ticket = create_ticket({ :status => 2, :requester_id => test_user.id, :subject => test_subject })
    log_in(test_user)
    get :show, params: { :id => test_ticket.display_id }
    put :add_people, params: { id: test_ticket.display_id,
                     helpdesk_ticket: { cc_email:
                                           { cc_emails: cc_email_arr.join(",")
                                           }
                                         } }
    test_ticket.reload
    flash[:notice].should be_eql(add_people_response(cc_email_arr.size))
    response.should redirect_to "/support/tickets/#{test_ticket.display_id}"
    @account.tickets.find_by(display_id: test_ticket.display_id).cc_email[:cc_emails].should be_eql([test_cc_email1, test_cc_email2])
  end

  it 'should able to share tickets with users from support portal' do
    test_subject = Faker::Lorem.sentence(word_count: 4)
    test_user = add_new_user(@account, { active: true } )
    test_share_user = add_new_user(@account, { active: true } )
    test_ticket = create_ticket({ status: 2, requester_id: test_user.id, subject: test_subject })
    log_in(test_user)
    put :add_people, params: { id: test_ticket.display_id, helpdesk_ticket: { cc_email: { cc_emails: [Faker::Internet.email, Faker::Internet.email].join(',') }, sharer_ids: [test_share_user.id, @user.id].join(',')} }
    test_ticket.reload
    msg = []
    msg << I18n.t('portal.added_emails_to_watchers', added_emails: 2)
    msg << I18n.t('portal.added_sharers_to_ticket', email_count: 2)
    flash[:notice].should be_eql(msg.flatten.join("<br/>"))
    response.should redirect_to "/support/tickets/#{test_ticket.display_id}"
  end

  it 'should throw valiation error when invalid users added as sharers' do
    @account.features.requester_share_tickets.create
    test_user = add_new_user(@account, { active: true } )
    test_ticket = create_ticket({ status: 2, requester_id: test_user.id, subject: Faker::Lorem.sentence(word_count: 4) })
    log_in(test_user)
    put :add_people, params: { id: test_ticket.display_id, helpdesk_ticket: { cc_email: {cc_emails: ''}, sharer_ids: "#{Faker::Number.number(digits: 8)}"} }
    flash[:error].should be_eql(I18n.t('portal.invalid_shared_users'))
    response.should redirect_to "/support/tickets/#{test_ticket.display_id}"
  ensure
    @account.features.requester_share_tickets.destroy
  end

  it 'should throw validation error when sharers added exceeds the maximum limit' do
    @account.features.requester_share_tickets.create
    sharer_user_list = @account.users.map(&:id)
    test_user = add_new_user(@account, { active: true } )
    users_count = sharer_user_list.length
    (users_count .. 52).each do
      sharer_user_list << add_new_user(@account, { active: true } ).id
    end
    test_ticket = create_ticket({ status: 2, requester_id: test_user.id, subject: Faker::Lorem.sentence(word_count: 4) })
    log_in(test_user)
    put :add_people, params: { id: test_ticket.display_id, helpdesk_ticket: { sharer_ids: sharer_user_list.join(',')} }
    flash[:error].should be_eql(I18n.t('portal.max_sharer_emails_added'))
    response.should redirect_to "/support/tickets/#{test_ticket.display_id}"
  ensure
    @account.features.requester_share_tickets.destroy
  end

  it 'should share ticket when sharers are part of current user department in MSP account' do
    @account.features.requester_share_tickets.create
    sharer_user_list = []
    dept = @account.departments.sample
    test_user = add_new_user(@account, { active: true, department_users_attributes: { department_id: dept.id.to_s }})
    (0..3).each do
      sharer_user_list << add_new_user(@account, { active: true, department_users_attributes: { department_id: dept.id.to_s }}).id
    end
    test_ticket = create_ticket({ status: 2, requester_id: test_user.id, subject: Faker::Lorem.sentence(word_count: 4) })
    log_in(test_user)
    allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
    put :add_people, params: { id: test_ticket.display_id, helpdesk_ticket: { cc_email: { cc_emails: [Faker::Internet.email, Faker::Internet.email].join(',') }, sharer_ids: sharer_user_list.join(',')} }
    msg = []
    msg << I18n.t('portal.added_emails_to_watchers', added_emails: 2)
    msg << I18n.t('portal.added_sharers_to_ticket', email_count: 4)
    flash[:notice].should be_eql(msg.flatten.join('<br/>'))
    response.should redirect_to "/support/tickets/#{test_ticket.display_id}"
  end

  it 'should share ticket when sharers are part of current user department and department share is enabled' do
    @account.features.requester_share_tickets.create
    sharer_user_list = []
    dept = @account.departments.sample
    test_user = add_new_user(@account, { active: true, department_users_attributes: { department_id: dept.id.to_s }})
    (0..3).each do
      sharer_user_list << add_new_user(@account, { active: true, department_users_attributes: { department_id: dept.id.to_s }}).id
    end
    test_ticket = create_ticket({ status: 2, requester_id: test_user.id, subject: Faker::Lorem.sentence(word_count: 4) })
    log_in(test_user)
    allow_any_instance_of(Account).to receive(:ticket_sharing_department_search?).and_return(true)
    put :add_people, params: { id: test_ticket.display_id, helpdesk_ticket: { cc_email: { cc_emails: [Faker::Internet.email, Faker::Internet.email].join(',') }, sharer_ids: sharer_user_list.join(',')} }
    msg = []
    msg << I18n.t('portal.added_emails_to_watchers', added_emails: 2)
    msg << I18n.t('portal.added_sharers_to_ticket', email_count: 4)
    flash[:notice].should be_eql(msg.flatten.join('<br/>'))
    response.should redirect_to "/support/tickets/#{test_ticket.display_id}"
  end

  it 'should throw validation error when current user not part of any department in MSP account' do
    @account.features.requester_share_tickets.create
    sharer_user_list = @account.users.map(&:id)
    test_user = add_new_user(@account, { active: true } )
    users_count = sharer_user_list.length
    (users_count .. 3).each do
      sharer_user_list << add_new_user(@account, { active: true } ).id
    end
    test_ticket = create_ticket({ status: 2, requester_id: test_user.id, subject: Faker::Lorem.sentence(word_count: 4) })
    log_in(test_user)
    allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
    put :add_people, params: { id: test_ticket.display_id, helpdesk_ticket: { sharer_ids: sharer_user_list.join(',')} }
    flash[:error].should be_eql(I18n.t('portal.current_user_not_part_of_any_department'))
    response.should redirect_to "/support/tickets/#{test_ticket.display_id}"
  end

  it 'should throw validation error when current user not part of any department and department share is enabled' do
    @account.features.requester_share_tickets.create
    sharer_user_list = @account.users.map(&:id)
    test_user = add_new_user(@account, { active: true } )
    users_count = sharer_user_list.length
    (users_count .. 3).each do
      sharer_user_list << add_new_user(@account, { active: true } ).id
    end
    test_ticket = create_ticket({ status: 2, requester_id: test_user.id, subject: Faker::Lorem.sentence(word_count: 4) })
    log_in(test_user)
    allow_any_instance_of(Account).to receive(:ticket_sharing_department_search?).and_return(true)
    put :add_people, params: { id: test_ticket.display_id, helpdesk_ticket: { sharer_ids: sharer_user_list.join(',')} }
    flash[:error].should be_eql(I18n.t('portal.current_user_not_part_of_any_department'))
    response.should redirect_to "/support/tickets/#{test_ticket.display_id}"
  end

  it 'should throw validation error when sharers not part of same department in MSP account' do
    @account.features.requester_share_tickets.create
    sharer_user_list = @account.users.map(&:id)
    test_user = add_new_user(@account, { active: true, department_users_attributes: { department_id: Account.current.departments.sample.id.to_s }})
    users_count = sharer_user_list.length
    (users_count .. 3).each do
      sharer_user_list << add_new_user(@account, { active: true } ).id
    end
    test_ticket = create_ticket({ status: 2, requester_id: test_user.id, subject: Faker::Lorem.sentence(word_count: 4) })
    log_in(test_user)
    allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
    put :add_people, params: { id: test_ticket.display_id, helpdesk_ticket: { sharer_ids: sharer_user_list.join(',')} }
    flash[:error].should be_eql(I18n.t('portal.shared_users_not_part_of_current_user_departments'))
    response.should redirect_to "/support/tickets/#{test_ticket.display_id}"
  end

  it 'should throw validation error when sharers not part of same department and department share is enabled' do
    @account.features.requester_share_tickets.create
    sharer_user_list = @account.users.map(&:id)
    test_user = add_new_user(@account, { active: true, department_users_attributes: { department_id: Account.current.departments.sample.id.to_s }})
    users_count = sharer_user_list.length
    (users_count .. 3).each do
      sharer_user_list << add_new_user(@account, { active: true } ).id
    end
    test_ticket = create_ticket({ status: 2, requester_id: test_user.id, subject: Faker::Lorem.sentence(word_count: 4) })
    log_in(test_user)
    allow_any_instance_of(Account).to receive(:ticket_sharing_department_search?).and_return(true)
    put :add_people, params: { id: test_ticket.display_id, helpdesk_ticket: { sharer_ids: sharer_user_list.join(',')} }
    flash[:error].should be_eql(I18n.t('portal.shared_users_not_part_of_current_user_departments'))
    response.should redirect_to "/support/tickets/#{test_ticket.display_id}"
  end

  it "should filter only closed tickets in list view" do
    test_user = add_new_user(@account,{:active => 1})
    open_ticket = create_ticket({ :status => 2, :requester_id => test_user.id, :subject => Faker::Lorem.sentence(word_count: 4) })
    closed_ticket = create_ticket({ :status => 5, :requester_id => test_user.id, :subject => Faker::Lorem.sentence(word_count: 4) })
    log_in(test_user)

    get :filter, params: { :wf_filter => "resolved_or_closed", :wf_order => "status", :wf_order_type => "asc" }

    response.should render_template 'support/tickets/_ticket_list'
    response.body.should =~ /#{closed_ticket.subject}/
    response.body.should_not =~ /#{open_ticket.subject}/
  end

  it "should call configure export" do
    test_user = add_new_user(@account,{:active => 1})
    test_ticket = create_ticket({ :status => 2, :requester_id => test_user.id, :subject => Faker::Lorem.sentence(word_count: 4) })
    log_in(test_user)

    get :configure_export

    response.should render_template 'support/tickets/configure_export'
    response.body.should =~ /Filter tickets created in/
  end

  it 'should export a ticket csv file', :sidekiq_testing_disable do
    test_user = FactoryBot.build(:user, account: @account, email: Faker::Internet.email, user_role: SpecConstants::CUSTOM_ROLE)
    test_user.save
    open_ticket = create_ticket({ :status => 2, :requester_id => test_user.id, :subject => Faker::Lorem.sentence(word_count: 4) })
    closed_ticket = create_ticket({ :status => 5, :requester_id => test_user.id, :subject => Faker::Lorem.sentence(word_count: 4) })
    log_in(test_user)

    start_date = Date.parse((Time.now - 2.day).to_s).strftime("%d %b, %Y");
    end_date = Date.parse((Time.now).to_s).strftime("%d %b, %Y");
    prev_job_count = Sidekiq::Queue.new("module_export").size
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
    Sidekiq::Queue.new("module_export").size.should eql prev_job_count + 1
  end

  it "should check whether user_email is already exists" do
    request.env["HTTP_ACCEPT"] = "application/json"
    get :check_email, params: { :v => Faker::Internet.email }
    item = JSON.parse(response.body)
    item["user_exists"].should be false
    expect(response).to be_successful
  end

  it "should return actual response for logged in user" do
    log_in(@user)
    obj = @user.departments.each_with_object({}) { |dept, depts_hash| depts_hash.merge!({ dept.id.to_s => dept.name }) }
    request.env["HTTP_ACCEPT"] = "application/json"
    get :check_email, params: { v: @user.email }
    item = JSON.parse(response.body)
    item['user_exists'].should be true
    expect(item['user_departments']).to eql(obj)
    expect(response).to be_successful
  end

  it "should redirect to new ticket creation page with flash error message if no request params are given - web requests" do
    post :create, params: {
                    meta: { user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_7_5) AppleWebKit/537.36\
                                              (KHTML, like Gecko) Chrome/32.0.1700.107 Safari/537.36",
                               referrer: ""}}
    response.should redirect_to  '/support/tickets/new'
  end

  it "should return the status code 422 if no request params are given - API requests" do
    request.env["HTTP_ACCEPT"] = "application/json"
    post :create, params: {}
    expect(response.status).to eq(422)
    expect(response.body).to include(I18n.t("portal.invalid_ticket_params"))
  end

  describe 'Check email', account_mode: :msp do
    before do
      allow_any_instance_of(Portal).to receive(:validate_cert_request_needed?).and_return(false)
      allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
      allow(controller).to receive(:current_portal).and_return(portal)
      request.env['HTTP_ACCEPT'] = 'application/json'
    end

    let(:client_email_domain ) { Faker::Internet.domain_name }
    let(:portal) { Portal.create!({ name: Faker::Lorem.word, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" }) }
    let!(:client) { create_client(primary: false, support_portal_id: portal.id, email_domains: client_email_domain) }

    context 'when user is logged out' do
      context 'when portal has a single client' do
        it 'returns false for user_exists with workspace id' do
          get :check_email, params: { v: "#{Faker::Name.first_name.downcase}@#{client_email_domain}" }
          expect(parsed_response['user_exists']).to be_falsey
          expect(parsed_response['workspace_id']).to eq(client.display_id)
          expect(response).to be_successful
        end
      end

      context 'when portal has more than one client' do
        context 'when only one client does not have domain' do
          let!(:client_without_domain) { create_client(primary: false, support_portal_id: portal.id) }

          it 'returns false for user_exists with fallback workspace id' do
            get :check_email, params: { v: Faker::Internet.email }
            expect(parsed_response['user_exists']).to be_falsey
            expect(parsed_response['workspace_id']).to eq(client_without_domain.display_id)
            expect(response).to be_successful
          end
        end

        context 'when two or more clients do not have domain' do
          let!(:client_without_domain1) { create_client(primary: false, support_portal_id: portal.id) }
          let!(:client_without_domain2) { create_client(primary: false, support_portal_id: portal.id) }

          context 'and user does not exist in any of these clients' do
            it 'returns false for user_exists with fallback as default client' do
              get :check_email, params: { v: Faker::Internet.email }
              expect(parsed_response['user_exists']).to be_falsey
              expect(parsed_response['workspace_id']).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
              expect(response).to be_successful
            end
          end

          context 'and user exists in one of these clients' do
            let!(:client_without_domain1_user) { @account.users.create(name: Faker::Name.name, email: Faker::Internet.email, member_workspaces: [client_without_domain1], helpdesk_agent: false) }

            it 'returns false for user_exists with ws id of specific client' do
              get :check_email, params: { v: client_without_domain1_user.email }
              expect(parsed_response['user_exists']).to be_falsey
              expect(parsed_response['workspace_id']).to eq(client_without_domain1.display_id)
              expect(response).to be_successful
            end
          end
        end
      end

      context 'when contact exists in another client' do
        before do
          allow(controller).to receive(:current_portal).and_return(new_portal)
        end

        let(:new_portal) { Portal.create!({ name: Faker::Lorem.word, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" }) }
        let!(:new_portal_client) { create_client(primary: false, support_portal_id: new_portal.id) }

        it 'returns false for user_exists with workspace id nil when contact exists in another client' do
          get :check_email, params: { v: "#{Faker::Name.first_name.downcase}@#{client_email_domain}" }
          expect(parsed_response['user_exists']).to be_falsey
          expect(parsed_response['workspace_id']).to be_nil
          expect(response).to be_successful
        end
      end
    end

    context 'when user is logged in' do
      let!(:another_client_email_domain) { Faker::Internet.domain_name }
      let!(:another_client) { create_client(primary: false, support_portal_id: portal.id, email_domains: another_client_email_domain) }

      context 'when portal contains single client with email domains' do
        let(:logged_in_contact) { @account.users.create(name: Faker::Name.name, email: Faker::Internet.email, member_workspaces: [client], helpdesk_agent: false, active: true) }

        before do
          log_in(logged_in_contact)
        end

        context 'when unknown user is entered' do
          it 'should return nil for unknown user who does not match the email domain' do
            get :check_email, params: { v: Faker::Internet.email }
            expect(parsed_response['user_exists']).to be_falsey
            expect(parsed_response['workspace_id']).to be_nil
            expect(response).to be_successful
          end

          it 'should return nil for unknown user with email domain of another client' do
            get :check_email, params: { v: "#{Faker::Name.first_name.downcase}@#{another_client_email_domain}" }
            expect(parsed_response['user_exists']).to be_falsey
            expect(parsed_response['workspace_id']).to be_nil
            expect(response).to be_successful
          end

          it 'should return workspace id for unknown user who matches the email domain' do
            get :check_email, params: { v: "#{Faker::Name.first_name.downcase}@#{client_email_domain}" }
            expect(parsed_response['user_exists']).to be_falsey
            expect(parsed_response['workspace_id']).to eql(client.display_id)
            expect(response).to be_successful
          end
        end

        context 'when known user is entered' do
          let(:client_with_domain_contact) { @account.users.create(name: Faker::Name.name, email: Faker::Internet.email, member_workspaces: [client], helpdesk_agent: false, active: true) }
          let(:another_client_contact) { @account.users.create(name: Faker::Name.name, email: Faker::Internet.email, member_workspaces: [another_client], helpdesk_agent: false, active: true) }

          it 'should return workspace id when user matches the email domain' do
            get :check_email, params: { v: client_with_domain_contact.email }
            expect(parsed_response['user_exists']).to be_truthy
            expect(parsed_response['workspace_id']).to eql(client.display_id)
            expect(response).to be_successful
          end

          it 'should return nil when user exists in another client' do
            get :check_email, params: { v: another_client_contact.email }
            expect(parsed_response['user_exists']).to be_truthy
            expect(parsed_response['workspace_id']).to be_nil
            expect(response).to be_successful
          end
        end
      end

      context 'when portal contains single client without email domains' do
        let(:client_without_domain) { create_client(primary: false, support_portal_id: portal.id) }
        let(:logged_in_contact) { @account.users.create(name: Faker::Name.name, email: Faker::Internet.email, member_workspaces: [client_without_domain], helpdesk_agent: false, active: true) }

        before do
          log_in(logged_in_contact)
        end

        context 'when unknown user is entered' do
          it 'should return current workspace_id when new email is used' do
            get :check_email, params: { v: Faker::Internet.email }
            expect(parsed_response['user_exists']).to be_falsey
            expect(parsed_response['workspace_id']).to eql(client_without_domain.display_id)
            expect(response).to be_successful
          end

          it 'should return nil if email domain of another client is used' do
            get :check_email, params: { v: "#{Faker::Name.first_name.downcase}@#{another_client_email_domain}" }
            expect(parsed_response['user_exists']).to be_falsey
            expect(parsed_response['workspace_id']).to be_nil
            expect(response).to be_successful
          end
        end

        context 'when known user is entered' do
          let(:client_without_domain_contact) { @account.users.create(name: Faker::Name.name, email: Faker::Internet.email, member_workspaces: [client_without_domain], helpdesk_agent: false, active: true) }
          let(:another_client_contact) { @account.users.create(name: Faker::Name.name, email: Faker::Internet.email, member_workspaces: [another_client], helpdesk_agent: false, active: true) }

          it 'should return current workspace_id when user exists in client' do
            get :check_email, params: { v: client_without_domain_contact.email }
            expect(parsed_response['user_exists']).to be_truthy
            expect(parsed_response['workspace_id']).to eql(client_without_domain.display_id)
            expect(response).to be_successful
          end

          it 'should return nil when user already exists in another client' do
            get :check_email, params: { v: another_client_contact.email }
            expect(parsed_response['user_exists']).to be_truthy
            expect(parsed_response['workspace_id']).to be_nil
            expect(response).to be_successful
          end
        end
      end
    end
  end

  describe "#verify translations" do
    before_all do
      @current_locale = I18n.locale
    end

    it "should render the default translation" do
      @english_user = add_new_user(@account)
      log_in(@english_user)
      I18n.locale = :en
      english = I18n.t("portal.tickets.export")
      get :index
      response.body.should =~ /#{english}/
      I18n.locale = @current_locale
    end

    it "should render the correct translation" do
      @french_user = add_new_user(@account,{language: "fr"})
      log_in(@french_user)
      I18n.locale = :fr
      french = I18n.t("portal.tickets.export")
      get :index
      response.body.should =~ /#{french}/
      I18n.locale = @current_locale
    end
  end
  describe "#Filter tickets based on filter params" do
    it "should view tickets of users in the same company" do
      department = create_itil_department
      dummy_user = add_new_user(@account)
      department_head = add_new_user(@account, { active: true, department_head: true } )
      department.add_members([dummy_user.id, department_head.id])
      test_ticket = create_ticket(subject: "Department ticket", status: ::Ticket::TicketField::TicketStatus::OPEN, requester_id: dummy_user.id, department_id: department.id )
      log_in(department_head)
      get :filter, params: { requester_email: department_head.email, wf_filter: 'open_or_pending', requested_by: department.id }, format: :json
      response.body.should =~ /Department ticket/
    end

    it "should view tickets of the users in all the companies under the department head" do
      department1 = create_itil_department
      department2 = create_itil_department
      dummy_user1 = add_new_user(@account)
      dummy_user2 = add_new_user(@account)
      department_head = add_new_user(@account, { active: true, department_head: true } )
      department1.add_members([dummy_user1.id, department_head.id])
      department2.add_members([dummy_user2.id, department_head.id])
      test_ticket_user1 = create_ticket(subject: "Department ticket1", status: ::Ticket::TicketField::TicketStatus::OPEN, requester_id: dummy_user1.id, department_id: department1.id )
      test_ticket_user2 = create_ticket(subject: "Department ticket2", status: ::Ticket::TicketField::TicketStatus::OPEN, requester_id: dummy_user2.id, department_id: department2.id )
      log_in(department_head)
      get :filter, params: { requester_email: department_head.email, wf_filter: 'open_or_pending', requested_by: ::Ticket::TicketsFilter::REQUESTED_BY_ALL }, format: :json
      response.body.should =~ /Department ticket1/
      response.body.should =~ /Department ticket2/
    end
    it "should not view tickets of users in the other company" do
      department1 = create_itil_department
      department2 = create_itil_department
      dummy_user = add_new_user(@account)
      department_head = add_new_user(@account, { active: true, department_head: true } )
      department1.add_members([dummy_user.id])
      department2.add_members([department_head.id])
      test_ticket = create_ticket(subject: "Department ticket", status: ::Ticket::TicketField::TicketStatus::OPEN, requester_id: dummy_user.id, department_id: department1.id )
      log_in(department_head)
      get :filter, params: { requester_email: department_head.email, wf_filter: 'open_or_pending', requested_by: department1.id }, format: :json
      response.body.should_not =~ /Department ticket/
    end

     it "should not view my other department tickets in department filter" do
      department1 = create_itil_department
      department2 = create_itil_department
      department_head = add_new_user(@account, { active: true, department_head: true } )
      department1.add_members([department_head.id])
      department2.add_members([department_head.id])
      test_ticket = create_ticket(subject: "Department ticket", status: ::Ticket::TicketField::TicketStatus::OPEN, requester_id: department_head.id, department_id: department1.id )
      log_in(department_head)
      get :filter, params: { requester_email: department_head.email, wf_filter: 'open_or_pending', requested_by: department2.id }, format: :json
      response.body.should_not =~ /Department ticket/
    end

  end

  describe 'GET #autocomplete' do

    it 'renders list of departments of the requester in json in the ticket show page' do
      department1 = create_itil_department
      department2 = create_itil_department
      dummy_user = add_new_user(@account)
      department1.add_members([dummy_user.id])
      department2.add_members([dummy_user.id])
      log_in(dummy_user)
      get :autocomplete_for_requesters, params: { :v => department1.name, :user_id => dummy_user.id, :email_id => dummy_user.email }, :format => 'json'
      result = parse_json(response)
      expected = result["results"].first["value"] == department1.name
      expected.should be(true)
    end
  end

  describe "portal_asset_search" do

    it "should fail when ci search in poratl is not enabled" do
      @account.ticket_fields.disable_portal_ci_search(@account) #disabling the redis key :portal_ci_search if set
      get :get_all_cis, params: { :search_term => @item1_name }
      @account.ticket_fields.enable_portal_ci_search(@account) #enabling the redis key :portal_ci_search if set
      expect(response).to be_successful
      response.body.should =~ /\"success\":false/
    end

    it "should fail when ci search in poratl is not enabled" do
      @account.ticket_fields.disable_portal_ci_search(@account) #disabling the redis key :portal_ci_search if set
      get :get_all_cis, params: { :search_term => @item1_name }
      @account.ticket_fields.enable_portal_ci_search(@account) #enabling the redis key :portal_ci_search if set
      expect(response).to be_successful
      response.body.should =~ /\"success\":false/
    end
  end

  context 'asset association search' do

    before_all do
      @account.ticket_fields.enable_portal_ci_search(@account)
    end

    before(:each) do
      RequestStore.store.delete(:requester_portal_asset_type_fields)
    end

    it "should return success false when there is an exception in search" do
      allow(Helpdesk::TicketField).to receive(:is_attach_ci_visible?).and_return(true)
      requester = add_new_user(@account, {})
      asset = create_config_item({ requester_id: requester.id, asset_tag: @search_term })
      @search_term = asset.name
      log_in(requester)
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_raise(StandardError.new('search failed'))
      get :get_all_cis, params: { search_term: @search_term }
      expect(response).to be_successful
      response.body.should =~ /\"success\":false/
    end

    it "should fail when ci search in portal is not enabled for search fields api" do
      @account.ticket_fields.disable_portal_ci_search(@account) # disabling the redis key :portal_ci_search if set
      get :get_all_cis, params: { search_term: "test" }
      @account.ticket_fields.enable_portal_ci_search(@account) # enabling the redis key :portal_ci_search if set
      expect(response).to be_successful
      response.body.should =~ /\"success\":false/
    end
  end

  describe "search_cc_emails" do

    before_all do
      @account = Account.fetch_by_id(@account.id)
      @account.make_current
      department = create_itil_department
      email1 = "dummyuser1@testing.com"
      email2 = "dummyuser2@testing.com"
      email3 = "dummyuser3@testing.com"
      department1 = create_itil_department
      @dummy_user1 = add_new_user(@account,{
        email: email1
      })
      @dummy_user2 = add_new_user(@account,{
        email: email2
      })
      @dummy_user3 = add_new_user(@account,{
        email: email3
      })
      department_ids = [department.id, department1.id]
      @dummy_user1.department_ids = department_ids
      @dummy_user2.department_ids = department_ids
    end

    context 'when portal_requester_search feature is enabled' do
      context 'when Display CC Field - Can CC only department users enabled' do
        it 'should list all user email belong to the current user department' do
          @account.features.portal_requester_search.create
          log_in(@dummy_user1)
          stub_request(:post, %r{/query})
            .to_return(status: 200, body: "{\"total\":2,\"results\":[{\"id\":#{@dummy_user1.id},\"document\":\"user\"},{\"id\":#{@dummy_user2.id},\"document\":\"user\"}]}", headers: {})
          allow_any_instance_of(Support::TicketsController).to receive(:department_user_query_privilege?).and_return(true)
          get :search_cc_emails, params: { query: 'testing' }, format: 'json'
          result = parse_json(response)
          expect(result['cc_emails'].present?).to eq(true)
          @account.features.portal_requester_search.destroy
        end
      end
      context 'when Display CC Field - Can CC any email address enabled' do
        it 'should list any user email' do
          @account.features.portal_requester_search.create
          log_in(@dummy_user1)
          stub_request(:post, %r{/query})
            .to_return(status: 200, body: "{\"total\":2,\"results\":[{\"id\":#{@dummy_user1.id},\"document\":\"user\"},{\"id\":#{@dummy_user2.id},\"document\":\"user\"}]}", headers: {})
          allow_any_instance_of(Support::TicketsController).to receive(:check_query_access).and_return(true)
          allow_any_instance_of(Support::TicketsController).to receive(:department_user_query_privilege?).and_return(false)
          get :search_cc_emails, params: { query: 'testing' }, format: 'json'
          result = parse_json(response)
          expect(result['cc_emails'].present?).to eq(true)
          @account.features.portal_requester_search.destroy
        end
        it 'should not list any user email when msp enabled' do
          @account.features.msp_plugin.create
          @account.features.portal_requester_search.create
          log_in(@dummy_user1)
          allow_any_instance_of(Support::TicketsController).to receive(:department_user_query_privilege?).and_return(false)
          stub_request(:post, %r{/query})
            .to_return(status: 403, body: {"failure": true, "reason":"access_denied"}.to_json, headers: {})
          get :search_cc_emails, params: { query: 'testing' }, format: 'json'
          result = parse_json(response)
          expect(response.status).to eq(403)
          expect(result['failure']).to eq(true)
          expect(result['reason']).to eq('access_denied')
          @account.features.portal_requester_search.destroy
          @account.features.msp_plugin.destroy
        end
      end
    end

    context 'when portal_requester_search feature is not enabled' do
      context 'when Display CC Field - Can CC only department users enabled' do
        it 'should list any user email belong to the current users department' do
          log_in(@dummy_user1)
          stub_request(:post, %r{/query})
            .to_return(status: 200, body: "{\"total\":2,\"results\":[{\"id\":#{@dummy_user1.id},\"document\":\"user\"},{\"id\":#{@dummy_user2.id},\"document\":\"user\"}]}", headers: {})
          allow_any_instance_of(Support::TicketsController).to receive(:department_user_query_privilege?).and_return(true)
          get :search_cc_emails, params: { query: 'testing' }, format: 'json'
          result = parse_json(response)
          expect(result['cc_emails'].present?).to eq(true)
        end
      end
      context 'when Display CC Field - Can CC any email address enabled' do
        it 'should not list any user email' do
          allow_any_instance_of(Support::TicketsController).to receive(:department_user_query_privilege?).and_return(false)
          allow_any_instance_of(Support::TicketsController).to receive(:portal_requester_search).and_return(false)
          stub_request(:post, %r{/query})
            .to_return(status: 403, body: {"failure": true, "reason":"access_denied"}.to_json, headers: {})
          get :search_cc_emails, params: { query: 'testing' }, format: 'json'
          result = parse_json(response)
          expect(response.status).to eq(403)
          expect(result['failure']).to eq(true)
          expect(result['reason']).to eq('access_denied')
        end
        it 'should not list any user email when msp enabled' do
          @account.features.msp_plugin.create
          allow_any_instance_of(Support::TicketsController).to receive(:department_user_query_privilege?).and_return(false)
          stub_request(:post, %r{/query})
            .to_return(status: 403, body: {"failure": true, "reason":"access_denied"}.to_json, headers: {})
          get :search_cc_emails, params: { query: 'testing' }, format: 'json'
          result = parse_json(response)
          expect(response.status).to eq(403)
          expect(result['failure']).to eq(true)
          expect(result['reason']).to eq('access_denied')
          @account.features.msp_plugin.destroy
        end
      end
    end
  end

  describe "portal_user_search" do
    before_all do
      department = create_itil_department
      department1 = create_itil_department
      @dummy_user1 = add_new_user(@account)
      @dummy_user2 = add_new_user(@account)
      @dummy_user3 = add_new_user(@account)
      department_ids = [department.id, department1.id]
      @dummy_user1.department_ids = department_ids
      @dummy_user2.department_ids = department_ids
    end

    before(:each) do
      log_in(@user)
    end

    context 'when sharing ticket flag is disabled' do
      it 'should throw validation error' do
        @account.reload.features.requester_share_tickets.destroy
        get :portal_user_search, params: { query: 'testing' }, format: 'json'
        result = parse_json(response)
        expect(response.status).to eq(403)
        expect(result['reason']).to eq('access_denied')
      end
    end

    context 'when sharing ticket flag is enabled' do

      it 'should list valid users when feature is present' do
        @account.features.requester_share_tickets.create
        log_in(@dummy_user3)
        get :portal_user_search, params: { query: "#{@dummy_user1.email}" }, format: 'json'
        result = parse_json(response)
        expect(result['results'].present?).to eq(true)
        expect(result['results'].first['email']).to eq(@dummy_user1.email)
      ensure
        @account.features.requester_share_tickets.destroy
      end

      it 'should list department users when msp portal is enabled' do
        @account.features.requester_share_tickets.create
        @account.features.msp_plugin.create
        log_in(@dummy_user1)
        get :portal_user_search, params: { query: "#{@dummy_user2.email}" }, format: 'json'
        result = parse_json(response)
        expect(result['results'].present?).to eq(true)
      ensure
        @account.features.requester_share_tickets.destroy
        @account.features.msp_plugin.destroy
      end

      it 'should list users from callbacks if search throws exception' do
        @account.features.requester_share_tickets.create
        get :portal_user_search, params: { query: "#{@dummy_user1.email}" }, format: 'json'
        result = parse_json(response)
        expect(result['results'].present?).to eq(true)
        expect(result['results'].first['email']).to eq(@dummy_user1.email)
      ensure
        @account.features.requester_share_tickets.destroy
      end
    end
  end

  # includes test for ticket export for a11y portal
  describe '#when support v2 is enabled' do
    before do
     log_in(@user)
     @export_ticket = create_ticket({ status: 2, requester_id: @user .id, subject: Faker::Lorem.sentence(word_count: 4) })
    end

    before(:each) do
      allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
    end

    context 'when export tickets is clicked' do
      it 'should render ticket export fields' do
        get :configure_export, format: :json
        expect(response).to have_http_status(:ok)
      end
    end

    context 'when fields are selected and exported' do
      it 'should enqueue export worker properly ' do
        start_date = Date.parse((Time.now - 2.day).to_s).strftime("%d %b, %Y")
        end_date = Date.parse((Time.now).to_s).strftime("%d %b, %Y")
        post :export_csv, params: { data_hash: '', format: 'csv',
                          date_filter: 30,
                          start_date: start_date,
                          end_date: end_date,
                          export_fields: { display_id: "Ticket Id", subject: "Subject"} }
        expect(response).to have_http_status(:ok)
      end
    end

    it 'should render ticket export fields with requester label' do
      field = @account.ticket_fields.find_by(name: 'status')
      field.update!(label_in_portal: 'Status in Requester Portal', visible_in_portal: true, editable_in_portal: true)
      get :configure_export, format: :json
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).detect { |i| i['value'] == 'status_name' } ['label']).to eq('Status in Requester Portal')
    end

    it 'should render department field with requester label if it is visible' do
      field = @account.ticket_fields.find_by(name: 'department')
      field.update!(label_in_portal: 'Department in Requester Portal', visible_in_portal: true, editable_in_portal: true)
      get :configure_export, format: :json
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).detect { |i| i['value'] == 'department_name' } ['label']).to eq('Department in Requester Portal')
    end

    it 'should not render department field with requester label if it is not visible' do
      field = @account.ticket_fields.find_by(name: 'department')
      field.update!(label_in_portal: 'Department in Requester Portal', visible_in_portal: false, editable_in_portal: false)
      get :configure_export, format: :json
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).detect { |i| i['value'] == 'department_name' }).to be_nil
    end

    it 'should render default_category field with requester label if it is visible' do
      field = @account.ticket_fields.find_by(name: 'category')
      field.update!(label_in_portal: 'Category in Requester Portal', visible_in_portal: true, editable_in_portal: true)
      get :configure_export, format: :json
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).detect { |i| i['value'] == 'category' } ['label']).to eq('Category in Requester Portal')
    end
  end

  describe 'restricted group' do
    before_all do
      @account = Account.fetch_by_id(@account.id)
      @account.make_current
      @account.features.secret_groups.create
      @first_department, @second_department = create_itil_department, create_itil_department
      @restricted_group_agent = add_test_agent(@account, {role: @group_role.id, department_head: true, department_users_attributes: { department_id: @first_department.id } })
      @restricted_group = create_group_with_agents(@account, restricted: true, agent_list: [@restricted_group_agent.id], leader_list: [@restricted_group_agent.id])
      @non_restricted_group_agent = add_test_agent(@account, {role: @group_role.id, department_head: true, department_users_attributes: { department_id: @first_department.id } })
      @non_restricted_group = create_group_with_agents(@account, restricted: false, agent_list: [@non_restricted_group_agent.id])
      @restricted_not_part = create_group_with_agents(@account, restricted: true, agent_list: [@restricted_group_agent.id], leader_list: [@restricted_group_agent.id])
      @first_department_restricted_group_ticket = create_ticket({department_id: @first_department.id}, @restricted_group)
      @first_department_unrestricted_group_ticket = create_ticket({department_id: @first_department.id}, @non_restricted_group)
      @first_department_ungrouped_ticket = create_ticket({department_id: @first_department.id})
      @first_dept_req = add_new_user( @account, { active: true, department_head: true, department_users_attributes: { department_id: @first_department.id } } )
      @second_dept_req = add_new_user( @account, { active: true, department_head: true, department_users_attributes: { department_id: @second_department.id } } )
      @first_dept_restricted_not_part_of_ticket = create_ticket({requester_id: @restricted_group_agent.id, department_id: @first_department.id}, @restricted_not_part)
      @normal_req = add_new_user( @account, { active: true} )
      @normal_req_non_restricted_group_ticket = create_ticket({requester_id: @normal_req.id}, @non_restricted_group)
      @normal_req_restricted_group_ticket = create_ticket({requester_id: @normal_req.id}, @restricted_group)
      @normal_req_no_group_ticket = create_ticket({requester_id: @normal_req.id})
    end

     context('index') do
      it 'should list tickets from restricted groups if the agent is part of the restricted group' do
        log_in(@restricted_group_agent)
        session[:requested_by] = -1
        get :index
        session[:requested_by] = 0
        expected_tickets = [@first_department_restricted_group_ticket.id, @first_dept_restricted_not_part_of_ticket.id, @first_department_unrestricted_group_ticket.id, @first_department_ungrouped_ticket.id]
        expect(assigns(:tickets).map(&:id)).to match_array(expected_tickets)
       end

     end

     context('show') do

      it 'should show ticket from restricted group if agent is part of the restricted group' do
        log_in(@restricted_group_agent)
        get :show, params: { id: @first_department_restricted_group_ticket.display_id }
        response.should redirect_to helpdesk_ticket_url
      end

      it 'should not show ticket from restricted groups if requester has can_see_associated_permissions' do
        log_in(@second_dept_req)
        get :show, params: { id: @first_department_restricted_group_ticket.display_id }
        response.should redirect_to support_login_path
      end

      it 'should show tickets from restricted groups if created by the the agent' do
        created_ticket = create_ticket({requester_id: @non_restricted_group_agent.id, department_id: @first_department.id}, @restricted_group)
        log_in(@non_restricted_group_agent)
        get :show, params: { id: created_ticket.display_id }
        response.should_not redirect_to support_login_path
        expect(assigns(:ticket).id).to eq(created_ticket.id)
      end

      it 'should show tickets from restricted groups if created by the the requester' do
        created_ticket = create_ticket({requester_id: @first_dept_req.id, department_id: @first_department.id}, @restricted_group)
        log_in(@first_dept_req)
        get :show, params: { id: created_ticket.display_id }
        response.should_not redirect_to support_login_path
        expect(assigns(:ticket).id).to eq(created_ticket.id)
      end

      it 'should show tickets from associated departments requester in non restricted groups' do
        created_ticket = create_ticket({department_id: @first_department.id}, @non_restricted_group)
        log_in(@first_dept_req)
        get :show, params: { id: created_ticket.display_id }
        response.should_not redirect_to support_login_path
        expect(assigns(:ticket).id).to eq(created_ticket.id)
      end

      it 'should show ticket from restricted groups if requester has can_see_associated_permissions' do
        log_in(@second_dept_req)
        get :show, params: { id: @first_department_restricted_group_ticket.display_id }
        response.should redirect_to support_login_path
      end

      it 'should show ticket that are shared with the requester' do
        ticket = create_ticket({requester_id: @first_dept_req.id}, @non_restricted_group)
        sharer_entity = ticket.sharer_subscriptions.build( user_id: @normal_req.id )
        sharer_entity.save
        ticket.reload
        log_in(@normal_req)
        get :show, params: { id: ticket.display_id }
        response.should_not redirect_to support_login_path
      end
    end

    context('assumed user') do

      it "should not show restricted group ticket to assumed user even though the ticket is created by the requester assumed" do
        Thread.current[:original_user_rec] = @restricted_agent
        session[:original_user] = @restricted_agent.id
        session[:assumed_user] = @normal_req.id
        get :show, params: { id: @normal_req_restricted_group_ticket.display_id }
        response.should redirect_to support_login_path
        Thread.current[:original_user_rec] = nil
        session.delete :original_user
        session.delete :assumed_user
      end
    end
  end

  describe 'closure rules' do

    before_all do
      Config.where(config_type: ::Config::TYPES[:closure_rules_ticket]).destroy_all
      @restricted_ticket_permission_role = create_role({ name: Faker::Name.name, privilege_list: [:view_problems] })
      @agent_with_restricted_ticket_permission = add_test_agent(@account, {role: @restricted_ticket_permission_role.id})
    end

    context 'when agent does not have ticket permission' do
      it 'should close ticket even if ticket doesnt have time entry' do
        log_in(@agent_with_restricted_ticket_permission)
        closure_rules = create_ticket_config({config: {ticket: {incident: {closed: ['check_ticket_time_tracker'], resolved:[]}, service_request: {closed: [], resolved: []}}}})
        ticket = create_ticket({requester_id: @agent_with_restricted_ticket_permission.id })
        post :close, params: { id: ticket.display_id }
        closure_rules.destroy
        @account.tickets.find_by(display_id: ticket.display_id).status.should be_eql(@closed_status)
      end

      it 'should close ticket even if child tickets are not closed' do
        log_in(@agent_with_restricted_ticket_permission)
        closure_rules = create_ticket_config({config: {ticket: {incident: {closed: ['check_child_tickets_closed_or_resolved'], resolved:[]}, service_request: {closed: [], resolved:[]}}}})
        parent_tkt = create_ticket({requester_id: @agent_with_restricted_ticket_permission.id })
        child_tkt = create_ticket({
                      requester_id: @agent_with_restricted_ticket_permission.id,
                      subject: "#{parent_tkt.subject}_child_tkt",
                      status: ::Ticket::TicketField::TicketStatus::OPEN })
        parent_tkt.minor_tickets_association.build(minor_ticket_id: child_tkt.id)
        parent_tkt.save
        post :close, params: { id: parent_tkt.display_id }
        closure_rules.destroy
        @account.tickets.find_by(display_id: parent_tkt.display_id).status.should be_eql(@closed_status)
      end
    end
  end

  describe 'validate_mandatory_fields' do
    context 'when mandatory_field_validator is valid' do
      it 'creates ticket' do
        Account.first.make_current
        User.first.make_current
        log_in(User.current)
        allow(::Support::TicketMandatoryFieldValidator).to receive(:valid?).and_return(true)
        post :create, params: { helpdesk_ticket: {
          requester_id: 1,
          subject: 'New Ticket',
          source: '3',
          status: '2',
          priority: '1',
          group_id: '',
          responder_id: '',
          ticket_body_attributes: { description_html: '<p>Testing ticket creation</p>' }
         }}, format: :json
        expect(response).to have_http_status(:ok)
      end
    end
    context 'when mandatory_field_validator returns false' do
      it 'returns flash and renders' do
        Account.first.make_current
        User.first.make_current
        log_in(User.current)
        allow_any_instance_of(Support::TicketsController).to receive_message_chain(:mandatory_field_validator, :valid?).and_return(false)
        allow_any_instance_of(Support::TicketsController).to receive(:set_portal_page)
        allow_any_instance_of(Support::TicketsController).to receive(:render)
        post :create, params: { helpdesk_ticket: {
          requester_id: 1,
          subject: 'New Ticket',
          source: '3',
          status: '2',
          priority: '1',
          group_id: '',
          responder_id: '',
          ticket_body_attributes: { description_html: '<p>Testing ticket creation</p>' }
         }}, format: :json
        flash[:error].should be_eql(I18n.t('closure_rules.ticket_errors.mandatory_fields'))
      end
    end
  end

  context 'ESM enabled account' do
    before(:each) do

      @new_workspace = create_workspace
    end

    it 'should create ticket with new workspace' do

      allow_any_instance_of(Workspace).to receive(:current).and_return(@new_workspace)
      Account.current.instance_variable_set("@current_workspace_#{@new_workspace.display_id}", nil)
      subject = "New Ticket #{Time.zone.now}"

      post :create, params: { helpdesk_ticket: {
                                     requester_id: 4.to_i,
                                     subject: subject,
                                     source: "3",
                                     status: "2",
                                     priority: "1",
                                     workspace_id: @new_workspace.display_id
                                    }
                            }
      test_ticket = @account.tickets.find_by(subject: subject)
      test_ticket.workspace_id.should be_eql @new_workspace.display_id

      get :show, params: { id: test_ticket.display_id }
      response.status.should be_eql(200)
    end

    it 'filter tickets should response workspace meta with applicable workspace_ids without issues' do

      allow_any_instance_of(Workspace).to receive(:current).and_return(@new_workspace)
      Account.current.instance_variable_set("@current_workspace_#{@new_workspace.display_id}", nil)
      post :create, params: { helpdesk_ticket: { requester_id: 4.to_i, subject: "New Ticket #{Time.zone.now}", source: "3", status: "2", priority: "1", workspace_id: @new_workspace.display_id } }
      get :filter, params: { wf_filter: "open_or_pending", wf_order: "status", wf_order_type: "asc" }
      expect(response).to be_successful
    end
  end

  context 'approval page in support portal V1' do
    before_all do
      category = create_service_category
      @item = create_service_item(category.id)
      @bundle_item = create_service_item_with_additional_items(category.id)
      @parent_tkt = create_ticket({requester_id: @user.id, ticket_type: "Service Request", status: 2})
      @child_tkt = create_ticket({ requester_id: @user.id, ticket_type: "Service Request", status: ::Ticket::TicketField::TicketStatus::OPEN })
      @parent_tkt.minor_tickets_association.build(minor_ticket_id: @child_tkt.id)
      @parent_tkt.save
    end

    it 'should render approval for child ticket' do
      create_service_request_approval({approvable: @child_tkt, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]})
      get :get_approver_details, params: { id: @parent_tkt.display_id, child_id: @child_tkt.id }
      expect(response).to be_successful
    end

    it 'should render approval for parent ticket' do
      create_catalog_requested_item(@parent_tkt.id, @item.id, 1)
      create_service_request_approval({approvable: @parent_tkt, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]})
      get :get_approver_details, params: { id: @parent_tkt.display_id, child_id: @child_tkt.id }
      expect(response).to be_successful
    end

    it 'should render approval for parent ticket without req item' do # for code coverage
      create_service_request_approval({approvable: @parent_tkt, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]})
      get :get_approver_details, params: { id: @parent_tkt.display_id, child_id: @child_tkt.id }
      expect(response).to be_successful
    end

    it 'should render approval for parent ticket without catalog item' do # for code coverage
      req_item = create_catalog_requested_item(@parent_tkt.id, @item.id, 1)
      req_item.item_id = nil
      req_item.save
      create_service_request_approval({approvable: @parent_tkt, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]})
      get :get_approver_details, params: { id: @parent_tkt.display_id, child_id: @child_tkt.id }
      expect(response).to be_successful
    end

    it 'should render approval for bundle item ticket' do
      parent_tkt = create_ticket({requester_id: @user.id, ticket_type: "Incident", status: 2})
      child_tkt = create_ticket({ requester_id: @user.id, ticket_type: "Service Request", status: ::Ticket::TicketField::TicketStatus::OPEN })
      parent_tkt.minor_tickets_association.build(minor_ticket_id: child_tkt.id)
      parent_tkt.save
      create_catalog_requested_item(@parent_tkt.id, @bundle_item.id, 1)
      create_service_request_approval({approvable: @parent_tkt, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]})
      get :get_approver_details, params: { id: @parent_tkt.display_id, child_id: @child_tkt.id }
      expect(response).to be_successful
    end

    it 'should not render approval for incident ticket' do
      parent_tkt = create_ticket({requester_id: @user.id, ticket_type: "Incident", status: 2})
      ticket = create_ticket({requester_id: @group_agent.id})
      create_service_request_approval({approvable: parent_tkt, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]})
      get :get_approver_details, params: { id: parent_tkt.display_id, child_id: ticket.id }
      expect(response).to be_successful
    end
  end

  describe 'Get Approvals from Approvals Service' do
    def client_type
      Approvals::V1::Private::Client
    end

    def service_name
      :Private
    end

    def rpc_name
      :SupportDetailApprovals
    end

    before(:each) do
      stub_private_api
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      @user = create_dummy_customer
    end

    context 'for valid logged in user' do
      it 'responds with service_request approver details' do
        service_request = create_service_request(requester_id: @user.id)
        log_in(@user)
        approvals_list = []
        approvals_list << support_detail_approvals_base_response(options: { approvable_id: service_request.id, approvable_type: service_request.class.name, user_id: @user.id, member_id: @user.id })
        approvals_list << support_detail_approvals_base_response(options: { approvable_id: service_request.id, approvable_type: service_request.class.name, user_id: @user.id, member_id: @user.id })
        mocked_response_hash = support_detail_approvals_list_response(list_response: approvals_list)
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        get :get_approver_details, params: { id: service_request.display_id, child_id: service_request.id }
        expect(response).to have_http_status(:ok)
      end

      it 'responds with empty response when no approvers are present' do
        service_request = create_service_request(requester_id: @user.id)
        log_in(@user)
        mocked_response_hash = support_detail_approvals_list_response(list_response: [])
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        get :get_approver_details, params: { id: service_request.display_id, child_id: service_request.id }
        expect(response).to have_http_status(:ok)
      end

      context 'if Device42 powered itam is enabled' do
        let(:url) { "#{Itam::ITAM_CONFIG['endpoint']}#{Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:config_items]}" }
        let(:now) { (Time.now.to_f * 1000).to_i }
        let(:test_subject) { "New Ticket #{now}" }

        before_all { @account.enable_itam_powered_from_device42! }

        before(:each) do
          log_in(@user)
          stub_request(:get, url)
            .with(query: hash_including('page' => '1', 'per_page' => '1000'))
            .to_return(
              status: 200,
              body: {
                assets: [{ asset_id: 1 }, { asset_id: 2 }],
                businessapps: [{businessapp_id: 7}, {businessapp_id: 8}],
                devices: [{ device_id: 3 }, { device_id: 4 }],
                resources: [{ id: 5 }, { id: 6 }]
              }.to_json,
              headers: { 'Content-Type' => 'application/json' }
            )
        end

        after(:all) { Account.current.clear_itam_powered_from_device42! }

        it 'creates ticket and associates CIs if asset_ids, resource_ids, device_ids and businessapp_ids are provided' do
          allow(Helpdesk::TicketField).to receive(:is_attach_ci_visible?).and_return(true)
          allow(::Support::TicketMandatoryFieldValidator).to receive(:valid?).and_return(true)
          post :create, params: { helpdesk_ticket: { requester_id: 1, subject: test_subject, source: '3', status: '2', priority: '1', group_id: '', responder_id: '', ticket_body_attributes: { description_html: '<p>Testing ticket creation</p>' }, device42_cmdb_requests_attributes: { asset_ids: '1, 2'  , device_ids: '3, 4', resource_ids: '5, 6', businessapp_ids: '7, 8'} }}, format: :json
          expect(response).to have_http_status(:ok)
          actual_pairs = @account.tickets.find_by(subject: test_subject).device42_cmdb_requests.map do |r|
            [r.item_id, r.item_type]
          end
          expect(actual_pairs).to match_array([[1, 1], [2, 1], [3, 3], [4, 3], [5, 4], [6, 4], [7, 2], [8, 2]])
        end

        it 'creates ticket and do not associates CIs if is_attach_ci_visible is not present ' do
          allow(Helpdesk::TicketField).to receive(:is_attach_ci_visible?).and_return(false)
          allow(::Support::TicketMandatoryFieldValidator).to receive(:valid?).and_return(true)
          post :create, params: { helpdesk_ticket: { requester_id: 1, subject: test_subject, source: '3', status: '2', priority: '1', group_id: '', responder_id: '', ticket_body_attributes: { description_html: '<p>Testing ticket creation</p>' }, device42_cmdb_requests_attributes: { asset_ids: '1, 2' } }}, format: :json
          @account.tickets.find_by(subject: test_subject).device42_cmdb_requests.count.should be_zero
          expect(response).to have_http_status(:ok)
        end
      end
    end
  end

  describe '#apply_workspace' do
    context 'when workspace id is given' do
      it 'assigns it' do
        patch(:apply_workspace, params: { helpdesk_ticket: { workspace_id: 1 } }, format: :js)
        assert_response(200)
      end
    end
  end

  context 'when account is MSP - Ticket view from support portal', account_mode: :msp do
    context 'when msp_client_acl is enabled' do
      before do
        @account.enable_msp_client_acl!
      end

      after do
        @account.clear_msp_client_acl!
      end

      let(:role) { create_role(privilege_list: %w[manage_tickets edit_ticket_properties]) }
      let(:global_workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
      let(:client) { create_client }
      let(:group) { create_group(@account, { workspace_id: global_workspace_id }) }
      let!(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, group_id: group.id, workspace_info: workspace_info }) }
      let(:sample_ticket) { create_ticket({ workspace_id: client.display_id, requester_id: user.id }) }
      let(:group_id) { nil }
      let(:workspace_info) { [] }

      before do
        login_as(user)
      end

      shared_examples 'successful view ticket from the support portal' do
        it 'requester is able to view ticket from the support portal' do
          get :show, controller_params({ id: sample_ticket.display_id })
          expect(response).to have_http_status(:ok)
        end
      end

      shared_examples 'successful redirect to the agent portal if the user has access to the client' do
        it 'redirects to the agent portal' do
          get :show, controller_params({ id: sample_ticket.display_id })
          expect(response).to have_http_status(:redirect)
        end
      end

      shared_examples 'ticket scope behaviors when requester has access to the client' do
        context 'when scope is specified_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
          let(:sample_ticket) { create_ticket({ workspace_id: client.display_id}, group) }
          let(:group_id) { group.id }

          include_examples 'successful redirect to the agent portal if the user has access to the client'
          # Reqester has scope as specified groups, and has access to the client of the ticket, so is redirected to the agent portal.
          # While the response is redirected, it does not mean the user can view ticket.
          # If they do not have the necessery permissions, it will be access denied

          context 'when group is not assigned to the tickets' do
            let(:sample_ticket) { create_ticket({ workspace_id: client.display_id }) }

            let(:workspace_info) do
              [
                {
                  workspace_id: global_workspace_id,
                  observer_of: [],
                  member_of: [group_id],
                  roles: [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: group_id }]
                }
              ]
            end
          end
          include_examples 'successful redirect to the agent portal if the user has access to the client'
        end

        context 'when scope is assigned_items' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
          let(:sample_ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }

          include_examples 'successful redirect to the agent portal if the user has access to the client'

          context 'when responder is not assigned to the tickets' do
            let(:sample_ticket) { create_ticket({ workspace_id: client.display_id, responder_id: nil }) }
          end

          include_examples 'successful redirect to the agent portal if the user has access to the client'
        end

        context 'when scope is member_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
          let(:sample_ticket) { create_ticket({workspace_id: client.display_id}, group) }
          let(:group_id) { group.id }

          include_examples 'successful redirect to the agent portal if the user has access to the client'

          context 'when group is not assigned to the tickets' do
            let(:sample_ticket) { create_ticket({workspace_id: client.display_id}) }
          end
          include_examples 'successful redirect to the agent portal if the user has access to the client'
        end
      end

      shared_examples 'ticket view from support portal when requester does not have access to client' do
        context 'when scope is entire_helpdesk' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }
          include_examples 'successful view ticket from the support portal' # Reqester has scope as entire helpdesk, but does not have access to the client of the ticket
        end

        context 'when scope is specified_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
          let(:sample_ticket) { create_ticket({workspace_id: client.display_id, requester_id: user.id}, group) }
          let(:group_id) { group.id }
          include_examples 'successful view ticket from the support portal' # Reqester has scope as specified groups, but does not have access to client of the ticket
        end

        context 'when scope is assigned_items' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
          let(:sample_ticket) { create_ticket({workspace_id: client.display_id, requester_id: user.id, responder_id: user.id}) }

          include_examples 'successful view ticket from the support portal' # Reqester has scope as assigned items, but does not have access to the client of the ticket
        end

        context 'when scope is member_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
          let(:sample_ticket) { create_ticket({workspace_id: client.display_id, requester_id: user.id}, group) }
          let(:group_id) { group.id }

          include_examples 'successful view ticket from the support portal' # Reqester has scope as member groups, but does not have access to the client of the ticket
        end
      end

      describe 'Ticket View from support portal' do
        context 'when user has access to all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: scope }
            ]
          end

          include_examples 'ticket scope behaviors when requester has access to the client'
        end

        context 'when user has access to both specific client and all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope },
              { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
            ]
          end

          include_examples 'ticket scope behaviors when requester has access to the client'
        end

        context "when user has access only to the ticket's client" do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope }
            ]
          end

          include_examples 'ticket scope behaviors when requester has access to the client'
        end

        context 'when user has access to a different client' do
          let(:new_client) { create_client }
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: new_client.display_id, assignment_scope: scope }
            ]
          end

          include_examples 'ticket view from support portal when requester does not have access to client'
        end
      end
    end
  end
end
