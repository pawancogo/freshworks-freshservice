require_relative '../../spec_helper'

describe Helpdesk::TicketsController do
  include TicketHelper
  include GroupHelper
  include RolesHelper
  include AccountHelper

  setup :activate_authlogic

  before do
    @account.reload
    @user = add_test_agent(@account)
    @group_name = "Tickets - #{Time.now}"
    @test_ticket = create_ticket({ :status => 2 }, create_group(@account, {:name => @group_name}))
    @group = @account.groups.find_by(name: @group_name)
    @test_group = create_group(@account, {:name => "Group-Bulk -Test #{Time.now}"})
    @request.host = @account.full_domain
    @request.user_agent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_7_5) AppleWebKit/537.36 
                                        (KHTML, like Gecko) Chrome/32.0.1700.107 Safari/537.36"
    log_in(@user)
  end

  it "should not create a new ticket without the required fields" do
    now = (Time.now.to_f*1000).to_i
    post :create, params: { :helpdesk_ticket => {:email => "",
                                       :requester_id => "", 
                                       :subject => "#{now}", 
                                       :ticket_type => "Question", 
                                       :source => "3", 
                                       :status => "2", 
                                       :priority => "1", 
                                       :group_id => "", 
                                       :responder_id => "", 
                                       :ticket_body_attributes => {"description_html"=>"<p>Testing</p>"}
                                      } }
    response.body.should =~ /Requester should have a valid email address/
    @account.tickets.find_by(subject: "#{now}").should be_nil
  end

  # Restricted access - global tickets props should not change where as tickets assined to restricted user should change..
  # Close -restricted access

  it "should not allow a restricted agent to close other agents' tickets" do
    rest_role = create_ticket_restricted_role
    restricted_role_arr = [{ role_id: rest_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] }]
    restricted_user = add_agent(@account, { name: Faker::Name.name, 
                                            email: Faker::Internet.email, 
                                            active: 1, 
                                            role: SpecConstants::DEFAULT_USER_ROLE,
                                            agent: 1,
                                            user_roles_attributes: restricted_role_arr,
                                            group_id: @group.id })
    global_agent_ticket = create_ticket({ status: 2 }, @group)
    global_agent_ticket.update(responder_id: @user.id)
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
    rest_role = create_ticket_restricted_role
    restricted_role_arr = [{ role_id: rest_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] }]
    restricted_user = add_agent(@account, { name: Faker::Name.name, 
                                            email: Faker::Internet.email, 
                                            active: 1, 
                                            role: SpecConstants::DEFAULT_USER_ROLE,
                                            agent: 1,
                                            user_roles_attributes: restricted_role_arr,
                                            group_id: @group.id })
    global_agent_ticket = create_ticket({ status: 2 }, @group)
    global_agent_ticket.update(responder_id: @user.id)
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
    rest_role = create_ticket_restricted_role
    restricted_role_arr = [{ role_id: rest_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] }]
    restricted_user = add_agent(@account, { name: Faker::Name.name, 
                                            email: Faker::Internet.email, 
                                            active: 1, 
                                            role: SpecConstants::DEFAULT_USER_ROLE,
                                            agent: 1,
                                            user_roles_attributes: restricted_role_arr,
                                            group_id: @group.id })
    global_agent_ticket = create_ticket({ status: 2 }, @group)
    global_agent_ticket.update(responder_id: @user.id, deleted: true)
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

  it "should not allow a restricted agent to assign tickets to others" do
    rest_role = create_ticket_restricted_role
    restricted_role_arr = [{ role_id: rest_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] }]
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
    global_agent_ticket.update(responder_id: @user.id)
    restricted_agent_ticket= create_ticket({ status: 2 })
    restricted_agent_ticket.update(responder_id: restricted_user.id)
    log_in(restricted_user)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :assign, params: { id: "multiple", responder_id: responder_user.id, ids: [global_agent_ticket.display_id, restricted_agent_ticket.display_id] }
    @account.tickets.find(global_agent_ticket.id).responder_id.should be_eql(@user.id)
    @account.tickets.find(restricted_agent_ticket.id).responder_id.should be_eql(responder_user.id)
  end

  # Pickup Tickets -restricted access

  it "should not allow a restricted agent to pickup tickets " do
    global_agent = add_agent(@account, { group_id: @group.id })
    user = create_dummy_customer
    global_agent_ticket = create_ticket({ status: 2, responder_id: global_agent.id }, @group)
    log_in(global_agent)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :pick_tickets, params: { id: "multiple", ids: [global_agent_ticket.display_id] }
    log_in(user)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :pick_tickets, params: { id: "multiple", ids: [global_agent_ticket.display_id] }
    @account.tickets.find(global_agent_ticket.id).responder_id.should be_eql(global_agent.id)    
  end

  # Flag spam -restricted access

  it "should not allow a restricted agent to mark tickets as spam" do
    rest_role = create_ticket_restricted_role
    restricted_role_arr = [{ role_id: rest_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] }]
    restricted_user = add_agent(@account, { name: Faker::Name.name, 
                                            email: Faker::Internet.email, 
                                            active: 1, 
                                            role: SpecConstants::DEFAULT_USER_ROLE,
                                            agent: 1,
                                            user_roles_attributes: restricted_role_arr,
                                            group_id: @group.id })
    global_agent_ticket = create_ticket({ status: 2 }, @group)
    global_agent_ticket.update(responder_id: @user.id)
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
                                            user_roles_attributes: group_role_arr,
                                            group_id: @test_group.id })
    global_agent_ticket = create_ticket({ status: 2 }, @group)
    global_agent_ticket.update(responder_id: @user.id)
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
                                            user_roles_attributes: group_role_arr,
                                            group_id: @test_group.id })
    global_agent_ticket = create_ticket({ status: 2 }, @group)
    global_agent_ticket.update(responder_id: @user.id)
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
                                            user_roles_attributes: group_role_arr,
                                            group_id: @test_group.id })
    global_agent_ticket = create_ticket({ status: 2 }, @group)
    global_agent_ticket.update(responder_id: @user.id, deleted: true)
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

  it "should not allow a group agent to assign tickets to others" do
    test_role = create_ticket_group_role
    group_role_arr = [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
    group_user = add_agent(@account, { name: Faker::Name.name, 
                                            email: Faker::Internet.email, 
                                            active: 1, 
                                            role: SpecConstants::DEFAULT_USER_ROLE,
                                            agent: 1,
                                            user_roles_attributes: group_role_arr,
                                            group_id: @test_group.id  })
    responder_user = add_agent(@account, { name: Faker::Name.name, 
                                            email: Faker::Internet.email, 
                                            active: 1, 
                                            role: SpecConstants::DEFAULT_USER_ROLE,
                                            agent: 1,
                                            role_ids: ["#{@account.roles.first.id}"] })
    global_agent_ticket = create_ticket({ status: 2, responder_id: @user.id })
    restricted_agent_ticket = create_ticket({ status: 2, responder_id: group_user.id })
    group_agent_ticket = create_ticket({ status: 2, responder_id: @user.id })
    log_in(group_user)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :assign, params: { id: "multiple", responder_id: responder_user.id, ids: [global_agent_ticket.display_id, restricted_agent_ticket.display_id, group_agent_ticket.display_id] }
    @account.tickets.find(global_agent_ticket.id).responder_id.should be_eql(@user.id)
    @account.tickets.find(restricted_agent_ticket.id).responder_id.should be_eql(responder_user.id)
    @account.tickets.find(group_agent_ticket.id).responder_id.should be_eql(@user.id)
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
                                            user_roles_attributes: group_role_arr,
                                            group_id: @test_group.id })
    global_agent = add_agent(@account, { group_id: @group.id})
    global_agent_ticket = create_ticket({ status: 2, responder_id: global_agent.id }, @group)
    group_agent_ticket = create_ticket({ status: 2 }, @test_group)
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
                                            user_roles_attributes: group_role_arr,
                                            group_id: @test_group.id })
    global_agent_ticket = create_ticket({ status: 2 }, @group)
    global_agent_ticket.update(responder_id: @user.id)
    group_agent_ticket = create_ticket({ status: 2 }, @test_group)
    group_agent_ticket.update(responder_id: group_user.id)
    log_in(group_user)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :spam, params: { id: "multiple", ids: [global_agent_ticket.display_id, group_agent_ticket.display_id] }
    @account.tickets.find(global_agent_ticket.id).spam.should be_eql(false)
    @account.tickets.find(group_agent_ticket.id).spam.should be_eql(true)
  end

end