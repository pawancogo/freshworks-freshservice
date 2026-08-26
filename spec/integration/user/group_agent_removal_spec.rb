# frozen_string_literal: true

require Rails.root.join('spec/support/itil/it_task_field_helper.rb')

# Converted from freshservice_automation/spec/ESM/user_management/acl/esm_acl_group_agent_removal_spec.rb
#
# Source testIDs: 61639493, 61639494, 61639495, 61639496, 61639497, 61639498
# All testIDs converted — one example per testID.
#
# Additional examples: open vs closed change agent_id after removal — parity with
# implicit view_change assertions in the original combined scenario
# (freshservice_automation/.../esm_acl_group_agent_removal_spec.rb). These use
# testID '-' (no separate ESM case id), consistent with other integration specs.
#
# UI-only assertions from testID 61639493 (browser page property checks for
# Agent field displaying "--") are omitted; the API verification of
# responder_id == nil provides equivalent coverage.

RSpec.describe 'ACL - Group Agent Removal: Cascading Unassignment', type: :request do
  include Integration::Core::TicketApiHelper
  include Integration::Core::ChangesApiHelper
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentRoleApiHelper
  include Integration::UserManagement::AgentGroupApiHelper
  include Itil::ItTaskFieldHelper

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }
  let(:cookie_headers) { headers.merge('HTTP_COOKIE' => generate_cookie(admin_user)) }
  let(:v2_headers) { headers.merge('Authorization' => generate_authorization_header(admin_user)) }

  before do
    @account.make_current
    # Other task-field specs add required custom fields; reset so create_ticket_task succeeds.
    reset_task_form(:ticket)

    allow_any_instance_of(Account).to receive(:agents_details_from_cache) { |acct|
      ::User.where(account_id: acct.id).users.technicians.select('id, name, string_uc02, email').to_a
    }
  end

  def find_it_agent_role_id
    roles_data = list_agent_roles(headers: cookie_headers)
    roles = roles_data['roles'] || []
    role = roles.find { |r| r['name'] == 'IT Agent' } ||
           roles.find { |r| r['name'].to_s.include?('IT Agent') }
    raise ArgumentError, 'IT Agent role not found' unless role

    id = role['id']
    raise ArgumentError, 'IT Agent role has no id' if id.nil?

    id
  end

  # Returns [agent_id, group_id] for an IT Agent in a group with the admin.
  def bootstrap_agent_with_group
    it_agent_role_id = find_it_agent_role_id
    agent = create_agent!(
      headers: cookie_headers,
      roles: [{ role_id: it_agent_role_id, assignment_scope: 'entire_helpdesk' }]
    )
    agent_id = agent['user_id'] || agent['id']
    group = create_agent_group!(
      headers: cookie_headers,
      members: [agent_id, admin_user.id]
    )
    [agent_id, group['id']]
  end

  def take_agent_out_of_group(group_id)
    Sidekiq::Testing.inline! do
      update_agent_group(
        id: group_id,
        members: [admin_user.id],
        headers: cookie_headers
      )
    end
  end

  def removal_scenario_change_attrs(agent_id:, group_id:)
    {
      headers: v2_headers,
      requester_id: admin_user.id,
      agent_id: agent_id, group_id: group_id,
      status: 1, priority: 2, change_type: 1, impact: 2, risk: 2,
      planned_start_date: Time.current.utc.iso8601,
      planned_end_date: (Time.current + 6.hours).utc.iso8601
    }
  end

  # ESM creates the second change closed (status 6); v2 create only allows initial stateflow status.
  def create_open_and_closed_change_ids(agent_id, group_id)
    attrs = removal_scenario_change_attrs(agent_id: agent_id, group_id: group_id)
    open_change = create_change!(**attrs)
    closed_change = create_change!(**attrs)
    @account.make_current
    Itil::Change.find_by!(display_id: closed_change['id'], account_id: @account.id)
      .update_columns(status: Itil::ChangeConstants::CLOSED)
    [open_change['id'], closed_change['id']]
  end

  def create_removal_scenario_tasks(open_ticket_id, agent_id, group_id)
    open_task_resp = create_ticket_task(
      ticket_id: open_ticket_id,
      body: {
        title: "Open task #{SecureRandom.hex(4)}",
        description: 'Open task for ACL test',
        due_date: (Time.current + 1.day).iso8601,
        status: 1, notify_before: 0,
        group_id: group_id, agent_id: agent_id
      },
      headers: v2_headers
    )
    completed_task_resp = create_ticket_task(
      ticket_id: open_ticket_id,
      body: {
        title: "Done task #{SecureRandom.hex(4)}",
        description: 'Completed task for ACL test',
        due_date: (Time.current + 1.day).iso8601,
        status: 3, notify_before: 0,
        group_id: group_id, agent_id: agent_id
      },
      headers: v2_headers
    )
    {
      open_task_id: open_task_resp['task']['id'],
      completed_task_id: completed_task_resp['task']['id']
    }
  end

  # Shared setup: create agent, group, tickets (open + resolved), tasks (open + completed),
  # changes (open + closed), then remove agent from group.
  def setup_group_removal_scenario
    agent_id, group_id = bootstrap_agent_with_group
    resolved_ticket = create_ticket!(
      headers: v2_headers,
      email: "acl_tkt_#{SecureRandom.hex(4)}@example.com",
      status: 4, priority: 2,
      group_id: group_id, responder_id: agent_id
    )
    open_ticket = create_ticket!(
      headers: v2_headers,
      email: "acl_tkt_#{SecureRandom.hex(4)}@example.com",
      status: 2, priority: 2,
      group_id: group_id, responder_id: agent_id
    )
    task_ids = create_removal_scenario_tasks(open_ticket['id'], agent_id, group_id)
    open_change_id, closed_change_id = create_open_and_closed_change_ids(agent_id, group_id)
    take_agent_out_of_group(group_id)

    {
      agent_id: agent_id, group_id: group_id,
      open_ticket_id: open_ticket['id'], resolved_ticket_id: resolved_ticket['id'],
      open_change_id: open_change_id, closed_change_id: closed_change_id
    }.merge(task_ids)
  end

  def create_reopen_scenario_fixtures(agent_id, group_id)
    resolved_ticket = create_ticket!(
      headers: v2_headers,
      email: "acl_reopen_#{SecureRandom.hex(4)}@example.com",
      status: 4, priority: 2,
      group_id: group_id, responder_id: agent_id
    )
    task_ticket = create_ticket!(
      headers: v2_headers,
      email: "acl_reopen_task_#{SecureRandom.hex(4)}@example.com",
      status: 2, priority: 2,
      group_id: group_id
    )
    completed_task_resp = create_ticket_task(
      ticket_id: task_ticket['id'],
      body: {
        title: "Reopen task #{SecureRandom.hex(4)}",
        description: 'Task for reopen test',
        due_date: (Time.current + 1.day).iso8601,
        status: 3, notify_before: 0,
        group_id: group_id, agent_id: agent_id
      },
      headers: v2_headers
    )
    {
      resolved_ticket_id: resolved_ticket['id'],
      task_ticket_id: task_ticket['id'],
      completed_task_id: completed_task_resp['task']['id']
    }
  end

  # Setup for reopen tests: agent, group, resolved ticket, completed task, then removal.
  def setup_reopen_scenario
    agent_id, group_id = bootstrap_agent_with_group
    ids = create_reopen_scenario_fixtures(agent_id, group_id)
    take_agent_out_of_group(group_id)

    { agent_id: agent_id, group_id: group_id }.merge(ids)
  end

  describe 'after agent removal from group' do
    # Classification: High Importance
    # Type: Functional
    # Scenario: Open ticket loses its responder when the assigned agent is removed from the group
    # Impact: Access control — agent should not remain assigned to items in a group they left
    it 'unassigns agent from open ticket', testID: '61639493' do
      ctx = setup_group_removal_scenario

      tkt = get_ticket(ticket_id: ctx[:open_ticket_id], headers: v2_headers)
      expect(tkt['ticket']['group_id']).to eq(ctx[:group_id])
      expect(tkt['ticket']['responder_id']).to be_nil
    end

    # Classification: High Importance
    # Type: Functional
    # Scenario: Resolved ticket retains its responder after agent is removed from group
    # Impact: Access control — closed items preserve historical assignment data
    it 'retains agent on resolved ticket', testID: '61639494' do
      ctx = setup_group_removal_scenario

      tkt = get_ticket(ticket_id: ctx[:resolved_ticket_id], headers: v2_headers)
      expect(tkt['ticket']['group_id']).to eq(ctx[:group_id])
      expect(tkt['ticket']['responder_id']).to eq(ctx[:agent_id])
    end

    # Classification: High Importance
    # Type: Functional
    # Scenario: Open task loses its agent when the assigned agent is removed from the group
    # Impact: Access control — open tasks must reflect current group membership
    it 'unassigns agent from open task', testID: '61639495' do
      ctx = setup_group_removal_scenario

      task = get_ticket_task(
        ticket_id: ctx[:open_ticket_id], task_id: ctx[:open_task_id], headers: v2_headers
      )
      expect(task['task']['group_id']).to eq(ctx[:group_id])
      expect(task['task']['agent_id']).to be_nil
    end

    # Classification: High Importance
    # Type: Functional
    # Scenario: Completed task retains its agent after agent is removed from group
    # Impact: Access control — completed tasks preserve historical assignment data
    it 'retains agent on completed task', testID: '61639496' do
      ctx = setup_group_removal_scenario

      task = get_ticket_task(
        ticket_id: ctx[:open_ticket_id], task_id: ctx[:completed_task_id], headers: v2_headers
      )
      expect(task['task']['group_id']).to eq(ctx[:group_id])
      expect(task['task']['agent_id']).to eq(ctx[:agent_id])
    end

    # Parity with original ESM: after removal, open change loses agent; closed change keeps it.
    # (Original: api_V2.view(@change_ids[0]) / @change_ids[1]) between ticket/task steps.)
    it 'unassigns agent from open change', testID: '-' do
      ctx = setup_group_removal_scenario

      change = get_change(change_id: ctx[:open_change_id], headers: v2_headers)
      expect(change['change']['group_id']).to eq(ctx[:group_id])
      expect(change['change']['agent_id']).to be_nil
    end

    it 'retains agent on closed change', testID: '-' do
      ctx = setup_group_removal_scenario

      change = get_change(change_id: ctx[:closed_change_id], headers: v2_headers)
      expect(change['change']['group_id']).to eq(ctx[:group_id])
      expect(change['change']['agent_id']).to eq(ctx[:agent_id])
    end
  end

  describe 'reopening items after agent removal from group' do
    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Reopening a resolved ticket after agent was removed from group also unassigns the agent
    # Impact: Access control — reopened items must reflect current group membership
    it 'unassigns agent from ticket when reopened', testID: '61639497' do
      ctx = setup_reopen_scenario

      update_ticket(ticket_id: ctx[:resolved_ticket_id], headers: v2_headers, status: 2)
      tkt = get_ticket(ticket_id: ctx[:resolved_ticket_id], headers: v2_headers)
      expect(tkt['ticket']['group_id']).to eq(ctx[:group_id])
      expect(tkt['ticket']['responder_id']).to be_nil
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Reopening a completed task after agent was removed from group also unassigns the agent
    # Impact: Access control — reopened tasks must reflect current group membership
    it 'unassigns agent from task when reopened', testID: '61639498' do
      ctx = setup_reopen_scenario

      update_ticket_task(
        ticket_id: ctx[:task_ticket_id],
        task_id: ctx[:completed_task_id],
        body: { status: 1 },
        headers: v2_headers
      )
      task = get_ticket_task(
        ticket_id: ctx[:task_ticket_id],
        task_id: ctx[:completed_task_id],
        headers: v2_headers
      )
      expect(task['task']['group_id']).to eq(ctx[:group_id])
      expect(task['task']['agent_id']).to be_nil
    end
  end
end
