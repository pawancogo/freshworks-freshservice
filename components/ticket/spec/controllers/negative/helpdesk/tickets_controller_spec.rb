require_relative '../../../spec_helper'

describe Helpdesk::TicketsController do
  include TicketHelper
  include RolesHelper
  include GroupHelper
  include AccountHelper

  setup :activate_authlogic

  before do
    @account.reload
    @agent.reload
    @group_name = "Tickets - #{Time.now}"
    @test_ticket = create_ticket({ :status => 2 }, create_group(@account, {:name => @group_name}))
    @group = @account.groups.find_by(name: @group_name)
    @test_group = create_group(@account, {:name => "Group-Bulk -Test #{Time.now}"})
    @agent.ticket_ui_preference = TicketConstants::CARD_VIEW
    @agent.save!(validate: false)
    log_in(@agent)
  end

  it "should not create a new ticket without the required fields" do
    now = (Time.now.to_f*1000).to_i
    post :create, params: { :helpdesk_ticket => {:email => "",
                                       :requester_id => "",
                                       :subject => "#{now}",
                                       ticket_type: SpecConstants::QUESTION,
                                       :source => "3",
                                       :status => "2",
                                       :priority => "1",
                                       :group_id => "",
                                       :responder_id => "",
                                       :ticket_body_attributes => {"description_html"=>"<p>Testing</p>"}
                                      } }
    response.body.should =~ /Requester should have a valid email address/
    @account.tickets.find_by(subject: now).should be_nil
  end

  # Restricted access - global tickets props should not change where as tickets assined to restricted user should change..
  # Close -restricted access

  it "should not allow a restricted agent to close other agents' tickets" do
    test_role = create_ticket_restricted_role
    restricted_role_arr = [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] }]
    restricted_user = add_agent(@account, { name: Faker::Name.name,
                                            email: Faker::Internet.email,
                                            active: 1,
                                            role: SpecConstants::DEFAULT_USER_ROLE,
                                            agent: 1,
                                            user_roles_attributes: restricted_role_arr,
                                            group_id: @group.id })
    global_agent_ticket = create_ticket({ status: 2 }, @group)
    global_agent_ticket.update(responder_id: @agent.id)
    restricted_agent_ticket = create_ticket({ status: 2 }, @group)
    restricted_agent_ticket.update(responder_id: restricted_user.id)
    log_in(restricted_user)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :close_multiple, params: { id: "multiple", ids: [global_agent_ticket.display_id, restricted_agent_ticket.display_id] }
    @account.tickets.find(global_agent_ticket.id).status.should be_eql(2)
    @account.tickets.find(restricted_agent_ticket.id).status.should be_eql(5)
  end

  # Delete -restricted access

  it "should not allow a restricted agent to delete other agent's tickets" do
    test_role = create_ticket_restricted_role
    restricted_role_arr = [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] }]
    restricted_user = add_agent(@account, { name: Faker::Name.name,
                                            email: Faker::Internet.email,
                                            active: 1,
                                            role: SpecConstants::DEFAULT_USER_ROLE,
                                            agent: 1,
                                            user_roles_attributes: restricted_role_arr,
                                            group_id: @group.id })
    global_agent_ticket = create_ticket({ status: 2 }, @group)
    global_agent_ticket.update(responder_id: @agent.id)

    restricted_agent_ticket = create_ticket({ status: 2 }, @group)
    restricted_agent_ticket.update(responder_id: restricted_user.id)
    log_in(restricted_user)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :destroy, params: { id: "multiple", ids: [global_agent_ticket.display_id, restricted_agent_ticket.display_id] }
    @account.tickets.find(global_agent_ticket.id).deleted.should be_eql(false)
    @account.tickets.find(restricted_agent_ticket.id).deleted.should be_eql(true)
  end

  # Empty trash -restricted access

  it "should not allow a restricted agent to delete other agent's tickets forever" do
    test_role = create_ticket_restricted_role
    restricted_role_arr = [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] }]
    restricted_user = add_agent(@account, { name: Faker::Name.name,
                                            email: Faker::Internet.email,
                                            active: 1,
                                            role: SpecConstants::DEFAULT_USER_ROLE,
                                            agent: 1,
                                            user_roles_attributes: restricted_role_arr,
                                            group_id: @group.id })
    global_agent_ticket = create_ticket({ status: 2 }, @group)
    global_agent_ticket.update(responder_id: @agent.id, deleted: true)
    restricted_agent_ticket = create_ticket({ status: 2 }, @group)
    restricted_agent_ticket.update(responder_id: restricted_user.id, deleted: true)
    log_in(restricted_user)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    Sidekiq::Testing.inline! do
      put :delete_forever, params: { id: "multiple", ids: [global_agent_ticket.display_id, restricted_agent_ticket.display_id] }
    end
    @account.tickets.find_by(id: global_agent_ticket.id).should_not be_nil
    @account.tickets.find_by(id: restricted_agent_ticket.id).should be_nil
  end

  # Assign -restricted access

  it "should not allow a restricted agent to assign tickets that arent visible to him to others" do
    test_role = create_ticket_restricted_role
    restricted_role_arr = [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] }]
    restricted_user = add_agent(@account, { name: Faker::Name.name,
                                            email: Faker::Internet.email,
                                            active: 1,
                                            role: SpecConstants::DEFAULT_USER_ROLE,
                                            agent: 1,
                                            user_roles_attributes: restricted_role_arr })
    responder_user = add_agent(@account, { name: Faker::Name.name,
                                            email: Faker::Internet.email,
                                            active: 1,
                                            role: SpecConstants::DEFAULT_USER_ROLE,
                                            agent: 1,
                                            ticket_permission: 1,
                                            role_ids: ["#{@account.roles.first.id}"] })
    global_agent_ticket = create_ticket({ status: 2 })
    global_agent_ticket.update(responder_id: @agent.id)
    restricted_agent_ticket = create_ticket({ status: 2 })
    restricted_agent_ticket.update(responder_id: restricted_user.id)
    log_in(restricted_user)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :assign, params: { id: "multiple", responder_id: responder_user.id, ids: [global_agent_ticket.display_id, restricted_agent_ticket.display_id] }
    @account.tickets.find(global_agent_ticket.id).responder_id.should be_eql(@agent.id)
    @account.tickets.find(restricted_agent_ticket.id).responder_id.should be_eql(responder_user.id)
  end

  # Pickup Tickets -restricted access

  it "should not allow a restricted agent to pickup tickets " do
    restricted_user = create_dummy_customer
    global_agent = add_agent(@account, { group_id: @group.id })
    global_agent_ticket = create_ticket({ status: 2, responder_id: global_agent.id }, @group)
    log_in(restricted_user)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :pick_tickets, params: { id: "multiple", ids: [global_agent_ticket.display_id] }
    @account.tickets.find(global_agent_ticket.id).responder_id.should be_eql(global_agent.id)
  end

  # Flag spam -restricted access

  it "should not allow a restricted agent to mark tickets as spam" do
    test_role = create_ticket_restricted_role
    restricted_role_arr = [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] }]
    restricted_user = add_agent(@account, { name: Faker::Name.name,
                                            email: Faker::Internet.email,
                                            active: 1,
                                            role: SpecConstants::DEFAULT_USER_ROLE,
                                            agent: 1,
                                            user_roles_attributes: restricted_role_arr,
                                            group_id: @group.id })
    global_agent_ticket = create_ticket({ status: 2 }, @group)
    global_agent_ticket.update(responder_id: @agent.id)
    restricted_agent_ticket = create_ticket({ status: 2 }, @group)
    restricted_agent_ticket.update(responder_id: restricted_user.id)
    log_in(restricted_user)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :spam, params: { id: "multiple", ids: [global_agent_ticket.display_id, restricted_agent_ticket.display_id] }
    @account.tickets.find(global_agent_ticket.id).spam.should be_eql(false)
    @account.tickets.find(restricted_agent_ticket.id).spam.should be_eql(true)
  end

  # Group access - global tickets props should not change where as tickets assigned to group user, tickets in that group should change
  # Close -group access

  it "should not allow a group agent to close other agents' tickets" do
    test_role = create_ticket_group_role
    group_role_arr = [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
    group_user = add_agent(@account, { name: Faker::Name.name,
                                            email: Faker::Internet.email,
                                            active: 1,
                                            role: SpecConstants::DEFAULT_USER_ROLE,
                                            agent: 1,
                                            ticket_permission: 2,
                                            user_roles_attributes: group_role_arr,
                                            group_id: @test_group.id })
    global_agent_ticket = create_ticket({ status: 2 }, @group)
    global_agent_ticket.update(responder_id: @agent.id)
    group_agent_ticket = create_ticket({ status: 2 }, @test_group)
    group_agent_ticket.update(responder_id: group_user.id)
    log_in(group_user)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :close_multiple, params: { id: "multiple", ids: [global_agent_ticket.display_id, group_agent_ticket.display_id] }
    @account.tickets.find(global_agent_ticket.id).status.should be_eql(2)
    @account.tickets.find(group_agent_ticket.id).status.should be_eql(5)
  end

  # Delete -group access

  it "should not allow a group agent to delete other agent's tickets" do
    test_role = create_ticket_group_role
    group_role_arr = [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
    group_user = add_agent(@account, { name: Faker::Name.name,
                                            email: Faker::Internet.email,
                                            active: 1,
                                            role: SpecConstants::DEFAULT_USER_ROLE,
                                            agent: 1,
                                            ticket_permission: 2,
                                            user_roles_attributes: group_role_arr,
                                            group_id: @test_group.id })
    global_agent_ticket = create_ticket({ status: 2 }, @group)
    global_agent_ticket.update(responder_id: @agent.id)
    group_agent_ticket = create_ticket({ status: 2 }, @test_group)
    group_agent_ticket.update(responder_id: group_user.id)
    log_in(group_user)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :destroy, params: { id: "multiple", ids: [global_agent_ticket.display_id, group_agent_ticket.display_id] }
    @account.tickets.find(global_agent_ticket.id).deleted.should be_eql(false)
    @account.tickets.find(group_agent_ticket.id).deleted.should be_eql(true)
  end

# Empty trash -group access

  it "should not allow a group agent to delete other agent's tickets forever" do
    test_role = create_ticket_group_role
    group_role_arr = [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
    group_user = add_agent(@account, { name: Faker::Name.name,
                                            email: Faker::Internet.email,
                                            active: 1,
                                            role: SpecConstants::DEFAULT_USER_ROLE,
                                            agent: 1,
                                            ticket_permission: 2,
                                            user_roles_attributes: group_role_arr,
                                            group_id: @test_group.id })
    global_agent_ticket = create_ticket({ status: 2 }, @group)
    global_agent_ticket.update(responder_id: @agent.id, deleted: true)
    group_agent_ticket = create_ticket({ status: 2 }, @test_group)
    group_agent_ticket.update(responder_id: group_user.id, deleted: true)
    log_in(group_user)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    Sidekiq::Testing.inline! do
      put :delete_forever, params: { id: "multiple", ids: [global_agent_ticket.display_id, group_agent_ticket.display_id] }
    end
    @account.tickets.find_by(id: global_agent_ticket.id).should_not be_nil
    @account.tickets.find_by(id: group_agent_ticket.id).should be_nil
  end

  # Assign -group access

  it "should not allow a group agent to assign tickets that arent visible to him to others" do
    test_role = create_ticket_group_role
    group_role_arr = [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
    group_user = add_agent(@account, { name: Faker::Name.name,
                                            email: Faker::Internet.email,
                                            active: 1,
                                            role: SpecConstants::DEFAULT_USER_ROLE,
                                            agent: 1,
                                            ticket_permission: 2,
                                            user_roles_attributes: group_role_arr,
                                            group_id: @test_group.id  })
    responder_user = add_agent(@account, { name: Faker::Name.name,
                                            email: Faker::Internet.email,
                                            active: 1,
                                            role: SpecConstants::DEFAULT_USER_ROLE,
                                            agent: 1,
                                            ticket_permission: 1,
                                            role_ids: ["#{@account.roles.first.id}"] })
    global_agent_ticket = create_ticket({ status: 2, responder_id: @agent.id })
    global_group_ticket = create_ticket({ status: 2 }, @group)
    group_agent_ticket = create_ticket({ status: 2, responder_id: group_user.id })
    local_group_ticket = create_ticket({ status: 2 }, @test_group)
    log_in(group_user)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :assign, params: { id: "multiple", responder_id: responder_user.id, ids: [global_agent_ticket.display_id, global_group_ticket.display_id, group_agent_ticket.display_id, local_group_ticket.display_id] }
    expect(@account.tickets.find(global_agent_ticket.id).responder_id).not_to eq(responder_user.id)
    expect(@account.tickets.find(global_group_ticket.id).responder_id).not_to eq(responder_user.id)
    expect(@account.tickets.find(group_agent_ticket.id).responder_id).to eq(responder_user.id)
    expect(@account.tickets.find(local_group_ticket.id).responder_id).not_to eq(responder_user.id)
  end

  # Pickup Tickets -group access

  it "should not allow a group agent to pickup tickets " do
    test_role = create_ticket_group_role
    group_role_arr = [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
    group_user = add_agent(@account, { name: Faker::Name.name,
                                            email: Faker::Internet.email,
                                            active: 1,
                                            role: SpecConstants::DEFAULT_USER_ROLE,
                                            agent: 1,
                                            ticket_permission: 2,
                                            user_roles_attributes: group_role_arr,
                                            group_id: @test_group.id  })
    global_agent = add_agent(@account, { group_id: @group.id })
    global_agent_ticket = create_ticket({ status: 2, responder_id: global_agent.id }, @group)
    group_agent_ticket = create_ticket({ status: 2, responder_id: group_user.id }, @test_group)
    log_in(group_user)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :pick_tickets, params: { id: "multiple", ids: [global_agent_ticket.display_id, group_agent_ticket.display_id] }
    @account.tickets.find(global_agent_ticket.id).responder_id.should be_eql(global_agent.id)
    @account.tickets.find(group_agent_ticket.id).responder_id.should be_eql(group_user.id)
  end

  # Flag spam -group access

  it "should not allow a group agent to mark tickets as spam" do
    test_role = create_ticket_group_role
    group_role_arr = [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
    group_user = add_agent(@account, { name: Faker::Name.name,
                                            email: Faker::Internet.email,
                                            active: 1,
                                            role: SpecConstants::DEFAULT_USER_ROLE,
                                            agent: 1,
                                            ticket_permission: 2,
                                            user_roles_attributes: group_role_arr,
                                            group_id: @test_group.id })
    global_agent_ticket = create_ticket({ status: 2 }, @group)
    global_agent_ticket.update(responder_id: @agent.id)
    group_agent_ticket = create_ticket({ status: 2 }, @test_group)
    group_agent_ticket.update(responder_id: group_user.id)
    log_in(group_user)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :spam, params: { id: "multiple", ids: [global_agent_ticket.display_id, group_agent_ticket.display_id] }
    @account.tickets.find(global_agent_ticket.id).spam.should be_eql(false)
    @account.tickets.find(group_agent_ticket.id).spam.should be_eql(true)
  end

  it "should throw an exception when redis fails" do
    ticket_1 = create_ticket
    ticket_2 = create_ticket
    ticket_3 = create_ticket
    allow_any_instance_of(Redis).to receive(:llen).and_raise('Exception')
    get :prevnext, params: { :id => ticket_2.display_id }
    assigns(:previous_ticket).should be_eql(ticket_1.display_id)
    assigns(:next_ticket).should be_eql(ticket_3.display_id)
  end

  it "should throw an exception when empty trash fails" do
    tkt1 = create_ticket({ :status => 2 }, @group)
    tkt2 = create_ticket({ :status => 2 }, @group)
    delete_tkt_arr = []
    delete_tkt_arr.push(tkt1.display_id.to_s, tkt2.display_id.to_s)
    delete :destroy, params: { :id => "multiple", :ids => delete_tkt_arr }
    Resque.inline = true
    delete :empty_trash
    Resque.inline = false
    @account.tickets.find_by(id: tkt1.id).should_not be_nil
    @account.tickets.find_by(id: tkt2.id).should_not be_nil
  end

  it "should render new and my open view when filter doesnt exist" do
    # Create two new tickets with open and close status. Ticket with closed status should not exist in the resulting view
    tkt1 = create_ticket({ :status => 2, :subject => "Open ticket to test view generated for non existing filter name" }, @group)
    tkt2 = create_ticket({ :status => 5, :subject => "Closed ticket to test view generated for non existing filter name" }, @group)
    get :index, params: { :filter_name => "no_viu_xists" }
    response.should render_template "helpdesk/tickets/index"
    response.body.should =~ /New & My Open Tickets/
    response.body.should =~ /#{tkt1.subject}/
    response.body.should_not =~ /#{tkt2.subject}/
  end

  it "should go to the index page even if redis fails to set adjacent tickets" do
    allow_any_instance_of(Account).to receive(:is_service_request_visible?).and_return(true)
    allow_any_instance_of(Redis).to receive(:get).and_return(nil)
    session_id = @request.session[:session_id]
    allow_any_instance_of(Redis).to receive(:get).with("#{$redis_namespace}:HELPDESK_TICKET_ADJACENTS:%{account_id}:%{user_id}:%{session_id}" % { account_id: Account.current.id, user_id: User.current.id, session_id: session_id }).and_raise('Exception')
    get 'index'
    response.should render_template "helpdesk/tickets/index"
    response.body.should =~ /New & My Open Tickets/
  end

end
