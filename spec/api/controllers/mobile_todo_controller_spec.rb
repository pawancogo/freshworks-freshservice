# frozen_string_literal: true
require 'spec_helper'

RSpec.describe MobileTodoController, type: :controller, v2_controller: true do
  include TicketHelper
  include Itil::ChangeHelper
  include Itil::ItilModuleHelper
  include MobileHelper

  REQ_ATTRS = %w[avatar_url deleted email forgotten helpdesk_agent id job_title location_id location_name mobile name phone vip_user]

  STATUS_ATTR = %w[id created_at updated_at status_id name]

  TASK_ATTR_MAPPING = {
    id: :display_id,
    title: :title,
    owner_id: :owner_id,
    taskable_type: :taskable_type,
    workspace_id: :workspace_id
  }

  CHANGE_ATTR_MAPPING = {
    id: :display_id,
    agent_id: :owner_id,
    requester_id: :requester_id,
    impact: :impact,
    status: :status,
    priority: :priority,
    risk: :risk,
    deleted: :deleted,
    workspace_id: :workspace_id,
    subject: :subject,
  }

  TICKET_ATTR_MAPPING = {
    id: :display_id,
    subject: :subject,
    responder_id: :responder_id,
    requester_id: :requester_id,
    status: :status,
    priority: :priority,
    spam: :spam,
    deleted: :deleted,
    workspace_id: :workspace_id,
  }

  before { setup }

  before_all do
    @date_param = Time.zone.now.beginning_of_day.utc
    @test_agent = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
    @change = create_change(user_id: @agent.id, planned_start_date: @date_param - 1.day, planned_end_date: @date_param, owner_id: @agent.id)
    @ticket = create_ticket({ requester_id: @agent.id, responder_id: @agent.id })
    @ticket2 = create_ticket({ requester_id: @agent.id, responder_id: @test_agent.id })
    @task = create_task({ user_id: @agent.id, owner_id: @agent.id, taskable_type: 'Itil::Change', taskable_id: @change.id, status: 1 })
    update_task( @task, {due_date: @date_param, skip_validation: true }) # overrides the due_date value from default OLA policy seeded
  end

  it 'should test the todo count is fetched properly' do
    stub_es_tickets_filter_call
    get :todo_count, params: { date: @date_param }, format: :json
    expect(json_response['results']['tasks']).to(eq(1))
    expect(json_response['results']['tickets']).to(eq(2))
    expect(json_response['results']['changes']).to(eq(1))
  end

  it 'should handle the invalid date value gracefully' do
    stub_es_tickets_filter_call
    get :todo_count, params: { date: 'invalid_value' }, format: :json
    expect(response.status).to be(200)
  end

  it 'should test the overdue count is fetched properly' do
    stub_es_tickets_filter_call
    get :overdue_count, params: { date: @date_param + 1.day }, format: :json
    expect(json_response['results']['tasks']).to(eq(1))
    expect(json_response['results']['tickets']).to(eq(2))
    expect(json_response['results']['changes']).to(eq(1))
  end

  it 'should test the overdue count is fetched properly for current date' do
    stub_es_tickets_filter_call
    get :overdue_count, format: :json
    expect(json_response['results']['tasks']).to(eq(1))
    expect(json_response['results']['tickets']).to(eq(2))
    expect(json_response['results']['changes']).to(eq(1))
  end

  it 'should test the todo list is fetched properly' do
    stub_es_tickets_filter_call
    get :todo_list, params: { date: @date_param }, format: :json
    expect(json_response['tasks'].count).to(eq(1))
    expect(json_response['tickets'].count).to(eq(2))
    expect(json_response['changes'].count).to(eq(1))

    verify_task_data(json_response)
    verify_change_data(json_response)
    verify_ticket_data(json_response)
  end

  it 'should test the overdue list is fetched properly' do
    stub_es_tickets_filter_call
    get :overdue_list, params: { date: @date_param + 1.day }, format: :json
    expect(json_response['tasks'].count).to(eq(1))
    expect(json_response['tickets'].count).to(eq(2))
    expect(json_response['changes'].count).to(eq(1))

    verify_task_data(json_response)
    verify_change_data(json_response)
    verify_ticket_data(json_response)
  end

  it 'should fetch the todo list for user without task_view privilege' do
    stub_es_tickets_filter_call
    allow_any_instance_of(Mobile::Todo).to(receive(:view_changes_privilege?).and_return(false))
    get :todo_list, params: { date: @date_param + 1.day }, format: :json
    expect(json_response['changes'].present?).to(be_falsey)
  end

  it 'should fetch the ticket summary by status, with agent filter applied' do
    get :tickets_summary_count, params: { agent_filter: true }, format: :json
    expect(json_response.keys).to match_array(%w[overdue due_today on_hold open new])
    expect(json_response['open']).to(eq(1))
  end

  it 'should fetch the ticket summary by status, without agent filter' do
    get :tickets_summary_count, params: { agent_filter: false }, format: :json
    expect(json_response['open']).to(eq(5)) # includes 3 seeded tickets
  end

  private

  def stub_es_tickets_filter_call
    allow_any_instance_of(Mobile::Todo).to(receive(:get_estickets_by_due_date).and_return([@ticket, @ticket2]))
    allow_any_instance_of(Mobile::Todo).to(receive(:get_estickets_by_due_date).with(true).and_return(2))
  end

  def verify_task_data(json_response)
    task_response = json_response['tasks'].sort_by { |t| t['id'] }.last
    verify_attributes(TASK_ATTR_MAPPING, @task, task_response)
    verify_key_presence(task_response, %w[is_editable group])
    expect(task_response['agent']).to(include('id' => @agent.id, 'name' => @agent.name))
  end

  def verify_change_data(json_response)
    change_response = json_response['changes'].sort_by { |t| t['id'] }.last
    verify_attributes(CHANGE_ATTR_MAPPING, @change, change_response)
    verify_key_presence(change_response, %w[custom_fields group department])
    expect(change_response['requester'].keys).to match_array(REQ_ATTRS)
    expect(change_response['agent']).to(include('id' => @agent.id, 'name' => @agent.name))
    expect(change_response['change_status'].keys).to(match_array(STATUS_ATTR))
  end

  def verify_ticket_data(json_response)
    ticket_response = json_response['tickets'].sort_by { |t| t['id'] }.last
    verify_attributes(TICKET_ATTR_MAPPING, @ticket2, ticket_response)
    ticket_attrs = %w[custom_fields category sub_category item_category group_id department_id due_by group department]
    verify_key_presence(ticket_response, ticket_attrs)
    expect(ticket_response['requester'].keys).to match_array(REQ_ATTRS)
    expect(ticket_response['responder'].keys).to match_array(%w[deleted email forgotten id mobile name phone])
    expect(ticket_response['ticket_status'].keys).to(match_array(STATUS_ATTR))
  end

  def verify_attributes(attr_mapping, object, serialized_response)
    expect(serialized_response.present?).to(be_truthy)
    attr_mapping.each do |key, attr|
      expect(serialized_response[key.to_s]).to(eq(object[attr]))
    end
  end

  def verify_key_presence(serialized_response, attribute_names)
    attribute_names.each { |attr| expect(serialized_response.key?(attr)).to(be_truthy) }
  end
end
