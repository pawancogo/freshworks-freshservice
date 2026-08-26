require_relative '../../../spec_helper'

describe Helpdesk::BulkTicketActionsController do
  include TicketHelper
  include GroupHelper
  include RolesHelper

  setup :activate_authlogic

  before do
    @account.reload
    @group_name="Bulk - #{Time.now}"
    @test_ticket = create_ticket({ :status => 2}, create_group(@account, {:name => @group_name}))
    @group = @account.groups.find_by(name: @group_name)
    log_in(@agent)
  end

# Bulk actions - restricted access

  it "should not allow restricted agent to update tickets not assigned to him" do
    rest_role = create_ticket_restricted_role
    restricted_role_arr = [{ role_id: rest_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] }]
    restricted_user = add_agent(@account, { :name => Faker::Name.name,
                                            :email => Faker::Internet.email,
                                            :active => 1,
                                            role: SpecConstants::DEFAULT_USER_ROLE,
                                            :agent => 1,
                                            :ticket_permission => 3,
                                            user_roles_attributes: restricted_role_arr
                                            })
    global_agent_ticket = create_ticket({ :status => 2 })
    global_agent_ticket.update(:responder_id => @agent.id)
    restricted_agent_ticket= create_ticket({ :status => 2 })
    restricted_agent_ticket.update(:responder_id =>restricted_user.id)
    log_in(restricted_user)
    ticket_reply_notes=Faker::Lorem.paragraph
    @request.env['HTTP_REFERER'] = 'sessions/new'
    status_before_update = global_agent_ticket.status
    priority_before_update = global_agent_ticket.priority
    ticket_type_before_update = global_agent_ticket.ticket_type
    Sidekiq::Testing.inline! do
    put :update_multiple, params: {
                            helpdesk_ticket: { ticket_type: SpecConstants::FEATURE_REQUEST,
                                                status: '4',
                                                priority: '4'
                                              },
                            :helpdesk_note => {},
                            :ids => [global_agent_ticket.display_id,restricted_agent_ticket.display_id] }
    end
    global_ticket=@account.tickets.find(global_agent_ticket.id)
    global_ticket.status.should be_eql(status_before_update)
    global_ticket.ticket_type.should be_eql(ticket_type_before_update)
    global_ticket.priority.should be_eql(priority_before_update)
    restricted_ticket=@account.tickets.find(restricted_agent_ticket.id)
    restricted_ticket.status.should be_eql(4)   
    restricted_ticket.ticket_type.should be_eql(SpecConstants::FEATURE_REQUEST)
    restricted_ticket.priority.should be_eql(4)
  end

  # Bulk actions - Group access

  it "should not allow group agent to update ticket properties outside his group" do
    group_role = create_ticket_group_role
    test_group = create_group(@account, {:name => "Group-Bulk -Test - #{Time.now}"})
    group_role_arr = [{ role_id: group_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
    group_user = add_agent(@account, { :name => Faker::Name.name,
                                            :email => Faker::Internet.email,
                                            :active => 1,
                                            role: SpecConstants::DEFAULT_USER_ROLE,
                                            :agent => 1,
                                            :ticket_permission => 2,
                                            user_roles_attributes: group_role_arr,
                                            :group_id => test_group.id})
    global_agent_ticket = create_ticket({ :status => 2 })
    global_agent_ticket.update(:responder_id => @agent.id)

    restricted_agent_ticket= create_ticket({ :status => 2 })
    restricted_agent_ticket.update(:responder_id =>group_user.id)

    group_agent_ticket =create_ticket({ :status => 2 },test_group)
    group_agent_ticket.update(:responder_id => group_user.id)
    group_id = test_group.id#create_group(@account, {:name => "Bulk123"}).id
    log_in(group_user)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    ticket_type_before_update = global_agent_ticket.ticket_type
    priority_before_update = global_agent_ticket.priority
    group_id_before_update = global_agent_ticket.group_id
    Sidekiq::Testing.inline! do
    put :update_multiple, params: { :helpdesk_note => {},
                            helpdesk_ticket: { ticket_type: SpecConstants::FEATURE_REQUEST,
                                                :status => "4",
                                                :priority => "4"
                                              },
                            :ids => [global_agent_ticket.display_id,restricted_agent_ticket.display_id,group_agent_ticket.display_id] }
    end
    global_ticket=@account.tickets.find(global_agent_ticket.id)
    global_ticket.status.should be_eql(2)
    global_ticket.ticket_type.should be_eql(ticket_type_before_update)
    global_ticket.priority.should be_eql(priority_before_update)
    restricted_ticket=@account.tickets.find(restricted_agent_ticket.id)    
    restricted_ticket.status.should be_eql(4)   
    restricted_ticket.ticket_type.should be_eql(SpecConstants::FEATURE_REQUEST)
    restricted_ticket.priority.should be_eql(4)
    group_ticket=@account.tickets.find(group_agent_ticket.id)   
    group_ticket.status.should be_eql(4)    
    group_ticket.ticket_type.should be_eql(SpecConstants::FEATURE_REQUEST)
    group_ticket.priority.should be_eql(4)
  end
end
