# frozen_string_literal: true

# Converted from:
#   freshservice_automation/spec/ESM/tpcr/tickets/private_api/esm_ticket_tasks_privilege_v2_spec.rb
#
# Automation parity notes (source +before(:all)+):
# - Group + agents use per-example +let+ (not +let_it_be+). +pin_database_connection+ in
#   +integration_spec_helper+ captures a specific connection in +before(:each)+ and stubs
#   +ActiveRecord::Base.connection+ to return it. Data created in +let_it_be+ (+before(:context)+)
#   is committed on a *different* connection before the pin, and the pinned connection's transaction
#   (via +use_transactional_fixtures+) may not see those rows — causing +GroupDelegator#invalid_users+
#   to reject the agent_ids ("There are no records matching the ids"). All working specs
#   (+groups_spec+, +esm_ticket_tasks_v2_spec+, +restricted_group_api_spec+) use per-example +let+
#   for both agents and groups for this reason.
# - Source typo: +@ticket_values_1+ / +@task_values_1+ reference +@group_id_1+ but only +@group_id+ is set; intent is +@group_id+.
# - Agent 1 ticket: +group_id+, +responder_id+ (+agent['id']+). (+department_id+ in automation is optional.)
# - Agent 2 ticket: +responder_id+ only (no +group_id+).
# - Tasks: admin creates via private API; agent uses cookie session (+61631219+–+61631226+).
require Rails.root.join('spec/support/itil/it_task_field_helper.rb')

RSpec.describe 'ESM Private API - Ticket Tasks Privileges',
               type: :request do
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentGroupApiHelper
  include Integration::UserManagement::AgentRoleApiHelper
  include Integration::Core::TicketApiHelper
  include ::Itil::ItTaskFieldHelper

  before_all do
    @account = make_account_current
    @account.reload
    enable_feature(:custom_roles)
  end

  let_it_be(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }

  let_it_be(:shared_requester_email) { "priv_requester_#{SecureRandom.hex(6)}@freshservice.com" }

  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end

  let(:cookie_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(admin_user)
    }
  end

  let(:custom_role) do
    result = create_role(
      name: "task_priv_role_#{SecureRandom.hex(4)}",
      role_type: 2,
      privileges: %w[manage_tickets reply_ticket forward_ticket edit_conversation merge_or_split_ticket edit_ticket_properties view_time_entries delete_ticket edit_note_own],
      headers: headers
    )
    raise Integration::SetupError,  "Role creation failed (HTTP #{response.status}): #{response.body}" unless result.is_a?(Hash) && result['role']
    result['role']
  end

  let(:agent1) do
    create_and_activate_agent_user(
      headers: cookie_headers,
      email: "agent1_#{SecureRandom.hex(6)}@freshservice.com",
      first_name: 'Agent1Priv',
      roles: [{ role_id: custom_role['id'], assignment_scope: 'assigned_items' }]
    )
  end

  let(:agent2) do
    create_and_activate_agent_user(
      headers: cookie_headers,
      email: "agent2_#{SecureRandom.hex(6)}@freshservice.com",
      first_name: 'Agent2Priv',
      roles: [{ role_id: custom_role['id'], assignment_scope: 'assigned_items' }]
    )
  end

  let(:group) do
    result = create_agent_group_v2(
      name: "group_#{SecureRandom.hex(4)}",
      agent_ids: [agent1.id],
      headers: headers
    )
    raise Integration::SetupError,  "Group creation failed (HTTP #{response.status}): #{response.body}" unless result.is_a?(Hash) && result['group']
    result['group']
  end

  let(:general_ticket) do
    result = create_ticket(
      subject: "general_ticket_#{SecureRandom.hex(4)}",
      description: '<div>General ticket for tasks privilege test</div>',
      email: shared_requester_email,
      priority: 2,
      status: 2,
      headers: headers
    )
    raise Integration::SetupError,  "Ticket creation failed (HTTP #{response.status}): #{response.body}" unless result.is_a?(Hash) && result['ticket']
    result['ticket']
  end

  let(:agent1_ticket) do
    result = create_ticket(
      subject: "agent1_ticket_#{SecureRandom.hex(4)}",
      description: '<div>Ticket for agent 1</div>',
      email: shared_requester_email,
      priority: 2,
      status: 2,
      workspace_id: group['workspace_id'],
      group_id: group['id'],
      responder_id: agent1.id,
      headers: headers
    )
    raise Integration::SetupError,  "Ticket creation failed (HTTP #{response.status}): #{response.body}" unless result.is_a?(Hash) && result['ticket']
    result['ticket']
  end

  let(:agent2_ticket) do
    result = create_ticket(
      subject: "agent2_ticket_#{SecureRandom.hex(4)}",
      description: '<div>Ticket for agent 2</div>',
      email: shared_requester_email,
      priority: 2,
      status: 2,
      workspace_id: group['workspace_id'],
      responder_id: agent2.id,
      headers: headers
    )
    raise Integration::SetupError,  "Ticket creation failed (HTTP #{response.status}): #{response.body}" unless result.is_a?(Hash) && result['ticket']
    result['ticket']
  end

  let(:admin_cookie_task_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(admin_user)
    }
  end

  let(:agent1_cookie_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(agent1)
    }
  end

  let(:read_agent1_cookie_headers) do
    {
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(agent1)
    }
  end

  let(:task_body) do
    {
      title: "task_#{SecureRandom.hex(4)}",
      description: 'Test task for privilege testing',
      due_date: DateTime.now.strftime('%Y-%m-%dT%H:%M:%S'),
      status: 1,
      notify_before: 900
    }
  end

  let(:task_body_agent1_as_assignee) do
    task_body.merge(agent_id: agent1.id, group_id: group['id'])
  end

  # Reset ticket task form so specs that add custom fields (e.g. attachment setup_* in
  # it_task_attachment_field_spec) do not make minimal task create payloads fail with 400.
  before do
    @account.make_current
    reset_task_form(:ticket)
  end

  after do
    make_account_current
  end

  after(:all) do
    make_account_current
    disable_feature(:custom_roles)
  end

  def expect_forbidden_response
    expect(response).to have_http_status(:forbidden),
      -> { "Expected 403 but got #{response.status}. Body: #{response.body}" }
    json = parse_response_body
    expect(json['code']).to eq('access_denied')
    expect(json['message']).to eq('You are not authorized to perform this action.')
  end

  describe 'agent editing own tasks' do
    it 'restricted agent can edit his own task on his ticket and on another agents ticket', testID: '61631219' do
      task_on_ticket1 = create_private_ticket_task(
        ticket_id: agent1_ticket['id'],
        body: task_body_agent1_as_assignee,
        headers: admin_cookie_task_headers
      )
      raise Integration::SetupError,  "Task creation failed (HTTP #{response.status}): #{response.body}" unless task_on_ticket1.is_a?(Hash) && task_on_ticket1['task']
      task_id1 = task_on_ticket1['task']['id']

      task_on_ticket2 = create_private_ticket_task(
        ticket_id: agent2_ticket['id'],
        body: task_body_agent1_as_assignee,
        headers: admin_cookie_task_headers
      )
      raise Integration::SetupError,  "Task creation failed (HTTP #{response.status}): #{response.body}" unless task_on_ticket2.is_a?(Hash) && task_on_ticket2['task']
      task_id2 = task_on_ticket2['task']['id']

      result1 = update_private_ticket_task(
        ticket_id: agent1_ticket['id'],
        task_id: task_id1,
        body: { status: 2 },
        headers: agent1_cookie_headers
      )
      expect(response).to have_http_status(:ok)
      expect(result1.dig('task', 'status')).to eq(2)

      result2 = update_private_ticket_task(
        ticket_id: agent2_ticket['id'],
        task_id: task_id2,
        body: { status: 2 },
        headers: agent1_cookie_headers
      )
      expect(response).to have_http_status(:ok)
      expect(result2.dig('task', 'status')).to eq(2)
    end
  end

  describe 'agent viewing tasks on own ticket' do
    it 'restricted agent can view all tasks of his own ticket', testID: '61631220' do
      admin_task = create_private_ticket_task(
        ticket_id: agent1_ticket['id'],
        body: task_body,
        headers: admin_cookie_task_headers
      )
      raise Integration::SetupError,  "Task creation failed (HTTP #{response.status}): #{response.body}" unless admin_task.is_a?(Hash) && admin_task['task']
      new_task_id = admin_task['task']['id']
      # Server may normalize due_date (OLA / timezone); compare to create response, not request body.
      expected_due_date = admin_task.dig('task', 'due_date')

      result = get_private_ticket_task(
        ticket_id: agent1_ticket['id'],
        task_id: new_task_id,
        headers: read_agent1_cookie_headers
      )

      expect(response).to have_http_status(:ok)
      aggregate_failures do
        expect(result.dig('task', 'status')).to eq(task_body[:status])
        expect(result.dig('task', 'title')).to eq(task_body[:title])
        expect(result.dig('task', 'human_display_id')).to include("TSK-#{new_task_id}")
        due = result.dig('task', 'due_date')
        expect(due).to be_present
        expect(Time.zone.parse(due.to_s)).to eq(Time.zone.parse(expected_due_date.to_s))
      end
    end

    it 'restricted agent can view assigned task details on own ticket', testID: '61631221' do
      assigned_task = create_private_ticket_task(
        ticket_id: agent1_ticket['id'],
        body: task_body_agent1_as_assignee,
        headers: admin_cookie_task_headers
      )
      raise Integration::SetupError,  "Task creation failed (HTTP #{response.status}): #{response.body}" unless assigned_task.is_a?(Hash) && assigned_task['task']
      task_id = assigned_task['task']['id']

      result = get_private_ticket_task(
        ticket_id: agent1_ticket['id'],
        task_id: task_id,
        headers: read_agent1_cookie_headers
      )

      expect(response).to have_http_status(:ok)
      aggregate_failures do
        expect(result.dig('task', 'human_display_id')).to include("TSK-#{task_id}")
        expect(result.dig('task', 'agent', 'id')).to eq(agent1_ticket['responder_id'])
        expect(result.dig('task', 'group', 'id')).to eq(group['id'])
      end
    end
  end

  describe 'agent cannot create tasks' do
    it 'restricted agent cannot create task for his own ticket', testID: '61631222' do
      create_private_ticket_task(
        ticket_id: agent1_ticket['id'],
        body: task_body,
        headers: agent1_cookie_headers
      )

      expect_forbidden_response
    end

    it 'restricted agent cannot create tasks on another agents ticket', testID: '61631224' do
      create_private_ticket_task(
        ticket_id: general_ticket['id'],
        body: task_body,
        headers: agent1_cookie_headers
      )

      expect_forbidden_response
    end
  end

  describe 'agent cannot delete or view tasks on other tickets' do
    it 'restricted agent cannot delete any tasks of another ticket', testID: '61631223' do
      admin_task = create_private_ticket_task(
        ticket_id: general_ticket['id'],
        body: task_body,
        headers: admin_cookie_task_headers
      )
      raise Integration::SetupError,  "Task creation failed (HTTP #{response.status}): #{response.body}" unless admin_task.is_a?(Hash) && admin_task['task']
      task_id = admin_task['task']['id']

      delete_private_ticket_task(
        ticket_id: general_ticket['id'],
        task_id: task_id,
        headers: agent1_cookie_headers
      )

      expect_forbidden_response
    end

    it 'restricted agent cannot view tasks of another ticket', testID: '61631225' do
      admin_task = create_private_ticket_task(
        ticket_id: general_ticket['id'],
        body: task_body,
        headers: admin_cookie_task_headers
      )
      raise Integration::SetupError,  "Task creation failed (HTTP #{response.status}): #{response.body}" unless admin_task.is_a?(Hash) && admin_task['task']
      task_id = admin_task['task']['id']

      get_private_ticket_task(
        ticket_id: general_ticket['id'],
        task_id: task_id,
        headers: read_agent1_cookie_headers
      )

      expect_forbidden_response
    end
  end

  describe 'agent cannot restore deleted task' do
    it 'restricted agent cannot restore a deleted task of another ticket', testID: '61631226' do
      admin_task = create_private_ticket_task(
        ticket_id: general_ticket['id'],
        body: task_body,
        headers: admin_cookie_task_headers
      )
      raise Integration::SetupError,  "Task creation failed (HTTP #{response.status}): #{response.body}" unless admin_task.is_a?(Hash) && admin_task['task']
      task_id = admin_task['task']['id']

      delete_private_ticket_task(
        ticket_id: general_ticket['id'],
        task_id: task_id,
        headers: admin_cookie_task_headers
      )

      put "/api/_/tickets/#{agent1_ticket['id']}/tasks/#{task_id}/restore?format=json",
          params: {}.to_json,
          headers: agent1_cookie_headers

      expect(response).to have_http_status(:not_found)
    end
  end
end
