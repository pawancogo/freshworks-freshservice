require 'spec_helper'

describe Mobile::TodoController do
  include TicketHelper
  include GroupHelper
  include MobileHelper
  include TaskHelper
  include Itil::ItilModuleHelper
  include Itil::ChangeHelper

  before(:each) do
  	api_login
    allow_any_instance_of(Itil::ItTask).to(receive(:update_dueby)).and_return(true)
	end
  
  before_all do
    @test_ticket = create_ticket({ :status => 2 }, create_group(@account, {:name => "Tickets"}))
  end

  it "should be an array" do 
    @params = {
            :taskable_id => @test_ticket.id, 
            :taskable_type => "Helpdesk::Ticket", 
            :user_id => @agent.id,
            :owner_id => @agent.id
          }
    task = create_task(@params)
    due_date = task.due_date.utc
		get :todo_list, {date: due_date}
		json_response["results"].should be_an_instance_of(Array) 
    json_response["results"].should_not be_empty 
	end

	it "should include counts" do 
		get :todo_count
    json_response["results"].should include("ticket_count","change_count","task_count")
	end

  it "should include over_due_count" do 
    get :overdue_count
    json_response["results"].should include("overdue_count")
  end

  it "should include overdue_list" do 
    get :overdue_list
    json_response["results"].should be_an_instance_of(Array) 
  end

  context 'Task custom status' do

    before_all do
      create_task_custom_statuses(:ticket)
      create_task_custom_statuses(:change)
    end

    before do
      @account.itil_tasks.destroy_all
    end

    it 'should list tasks mapped to custom status also in mobile TODO' do
      ticket = create_ticket({ requester_id: @agent.id, responder_id: @agent.id })
      change = create_change(user_id: @agent.id)
      due_date = Time.zone.now.utc

      2.times { create_task({ title: 'open tasks', user_id: @agent.id, owner_id: @agent.id, description: Faker::Lorem.paragraph, taskable_type: 'Itil::Change', taskable_id: change.id , status: 2, due_date: due_date }) }
      2.times { create_task({ title: 'ola paused tasks', user_id: @agent.id, owner_id: @agent.id, description: Faker::Lorem.paragraph, taskable_type: 'Helpdesk::Ticket', taskable_id: ticket.id , status: 12, due_date: due_date }) }
      2.times { create_task({ title: 'completed tasks', user_id: @agent.id, owner_id: @agent.id, description: Faker::Lorem.paragraph, taskable_type: 'Itil::Change', taskable_id: change.id , status: 3, due_date: due_date }) }
      2.times { create_task({ title: 'ola enabled tasks', user_id: @agent.id, owner_id: @agent.id, description: Faker::Lorem.paragraph, taskable_type: 'Helpdesk::Ticket', taskable_id: ticket.id , status: 11, due_date: due_date }) }

      get :todo_list, params: { date: due_date }
      json_response['results'].should be_an_instance_of(Array)
      json_response['results'].should_not be_empty
      expect(json_response["results"].count).to be(4) # should not include ola paused tasks
    ensure
      ticket.destroy
      change.destroy
    end

    it 'should list tasks mapped to custom status also in mobile overdue list' do
      ticket = create_ticket({ requester_id: @agent.id, responder_id: @agent.id })
      change = create_change(user_id: @agent.id)
      task_due_date = Time.zone.now.utc - 1.day
      due_date = Time.zone.now.utc

      2.times { create_task({ title: 'open tasks', user_id: @agent.id, owner_id: @agent.id, description: Faker::Lorem.paragraph, taskable_type: 'Itil::Change', taskable_id: change.id , status: 2, due_date: task_due_date }) }
      2.times { create_task({ title: 'ola paused tasks', user_id: @agent.id, owner_id: @agent.id, description: Faker::Lorem.paragraph, taskable_type: 'Helpdesk::Ticket', taskable_id: ticket.id , status: 12, due_date: task_due_date }) }
      2.times { create_task({ title: 'completed tasks', user_id: @agent.id, owner_id: @agent.id, description: Faker::Lorem.paragraph, taskable_type: 'Itil::Change', taskable_id: change.id , status: 3, due_date: task_due_date }) }
      2.times { create_task({ title: 'ola enabled tasks', user_id: @agent.id, owner_id: @agent.id, description: Faker::Lorem.paragraph, taskable_type: 'Helpdesk::Ticket', taskable_id: ticket.id , status: 11, due_date: due_date + 1.day }) }

      get :overdue_list, params: { date: due_date }
      json_response['results'].should be_an_instance_of(Array)
      json_response['results'].should_not be_empty
      expect(json_response["results"].count).to be(2) # should not include ola paused tasks
    ensure
      ticket.destroy
      change.destroy
    end
  end
end