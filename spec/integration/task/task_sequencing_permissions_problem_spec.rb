# frozen_string_literal: true

require Rails.root.join('spec/support/itil/it_task_field_helper.rb')

# Converted from:
# freshservice_automation/spec/ESM/tpcr/task_sequencing/task_seq_permissions_prblm_spec.rb
#
# Hybrid source spec (UI + API). API-assertable test cases are converted.
# UI-only tests that check element visibility (button hidden, menu absent) remain
# Skipped — they test frontend rendering, not backend authorization.
# UI tests that verify reorder/dependency denial have been converted to API 403
# tests (the server enforces the same permission the UI hides).
#
# Routes exercised:
#   POST   /api/v2/problems/:problem_id/tasks           → create (403 / 201)
#   PUT    /api/v2/problems/:problem_id/tasks/:task_id   → update (403 / 200)
#   DELETE /api/v2/problems/:problem_id/tasks/:task_id   → destroy (403 / 204)
#   GET    /api/v2/problems/:problem_id/tasks            → index
#   PUT    /api/_/problems/:problem_id/tasks/update       → reorder (sequencing)
#   PUT    /api/_/problems/:problem_id/tasks/update-dependency → toggle dependency
RSpec.describe 'Task Sequencing — Problem Task Permissions', type: :request do
  include Integration::Core::ProblemApiHelper
  include Integration::UserManagement::AgentRoleApiHelper
  include ::Itil::ItTaskFieldHelper

  before_all do
    @account = make_account_current
    reset_task_form(:problem)
  end

  let_it_be(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }

  let(:headers) do
    { 'Authorization' => generate_authorization_header(admin_user), 'Content-Type' => 'application/json' }
  end

  let(:cookie_headers) do
    { 'HTTP_COOKIE' => generate_cookie(admin_user), 'Content-Type' => 'application/json' }
  end

  before do
    @account.make_current
    allow_any_instance_of(FreshpipeServices::BaseService).to receive(:from_consumer).and_return([])
  end

  after do
    Account.reset_current_account
    Workspace.reset_current
  end

  # ── Helpers ─────────────────────────────────────────────────────────

  def restore_test_context
    @account.make_current
    ws = @account.workspaces.find_by(primary: true) || @account.workspaces.first
    ws&.make_current
  end

  def create_problem_for_test
    restore_test_context
    problem = create_problem!(headers: headers, email: admin_user.email)
    restore_test_context
    problem
  end

  def create_task_on_problem(problem_id)
    restore_test_context
    body = { title: "Task #{SecureRandom.hex(4)}", status: 1, notify_before: 0 }
    create_problem_task(problem_id: problem_id, body: body, headers: headers)
    restore_test_context
    parse_response_body!(expected_statuses: [201], resource_name: 'task')&.dig('task')
  end

  def agent_v2_headers(agent)
    { 'Authorization' => generate_authorization_header(agent), 'Content-Type' => 'application/json' }
  end

  def agent_cookie_headers(agent)
    { 'HTTP_COOKIE' => generate_cookie(agent), 'Content-Type' => 'application/json' }
  end

  def expect_forbidden_response(json)
    expect(response).to have_http_status(:forbidden)
    expect(json['code']).to eq('access_denied')
    expect(json['message']).to eq('You are not authorized to perform this action.')
  end

  # ── View permission: API denial tests ───────────────────────────────

  describe 'agent with view-only problem permission (no manage_problem_tasks)' do
    let(:view_agent) do
      restore_test_context
      agent = create_restricted_agent(
        privilege_list: %w[view_problems],
        cookie_headers: cookie_headers
      )
      restore_test_context
      user = User.find(agent['id'])
      user.update_column(:active, true)
      user
    end

    let(:problem) { create_problem_for_test }

    it 'cannot create tasks via API', testID: '61684458' do
      task_body = { title: 'Api created task' }
      create_problem_task(problem_id: problem['id'], body: task_body,
                          headers: agent_v2_headers(view_agent))

      json = parse_response_body
      expect_forbidden_response(json)
    end

    it 'cannot update tasks via API', testID: '61684460' do
      task = create_task_on_problem(problem['id'])
      update_problem_task(problem_id: problem['id'], task_id: task['id'],
                          body: { title: 'Api updated task' },
                          headers: agent_v2_headers(view_agent))

      json = parse_response_body
      expect_forbidden_response(json)
    end

    it 'cannot delete tasks via API', testID: '61684461' do
      task = create_task_on_problem(problem['id'])
      delete_problem_task(problem_id: problem['id'], task_id: task['id'],
                          headers: agent_v2_headers(view_agent))

      json = parse_response_body
      expect_forbidden_response(json)
    end

    it 'cannot reorder tasks via API', testID: '61684468' do
      task1 = create_task_on_problem(problem['id'])

      update_problem_task_sequence(
        problem_id: problem['id'],
        body: { action: 'update', id: task1['id'], stack_rank: 2 },
        headers: agent_cookie_headers(view_agent)
      )

      expect(response).to have_http_status(:forbidden)
    end

    it 'cannot toggle task dependency via API', testID: '61684469' do
      create_task_on_problem(problem['id'])

      update_problem_task_dependency(
        problem_id: problem['id'],
        dependency_type: 'fs_dependency',
        retain_completed_tasks: true,
        headers: agent_cookie_headers(view_agent)
      )

      expect(response).to have_http_status(:forbidden)
    end
  end

  # ── Create/edit permission: API success tests ───────────────────────

  describe 'agent with manage_problem_tasks permission' do
    let(:edit_agent) do
      restore_test_context
      agent = create_restricted_agent(
        privilege_list: %w[view_problems manage_problem_tasks],
        cookie_headers: cookie_headers
      )
      restore_test_context
      user = User.find(agent['id'])
      user.update_column(:active, true)
      user
    end

    let(:problem) { create_problem_for_test }

    it 'can create tasks via API', testID: '61684465' do
      body = { title: 'Api created task', status: 1, notify_before: 0 }
      create_problem_task(problem_id: problem['id'], body: body,
                          headers: agent_v2_headers(edit_agent))

      expect(response).to have_http_status(:created)
      json = parse_response_body
      expect(json.dig('task', 'title')).to eq('Api created task')
    end

    it 'can update tasks via API', testID: '61684466' do
      task = create_task_on_problem(problem['id'])
      update_problem_task(problem_id: problem['id'], task_id: task['id'],
                          body: { title: 'Api updated task' },
                          headers: agent_v2_headers(edit_agent))

      expect(response).to have_http_status(:ok)
      json = parse_response_body
      expect(json.dig('task', 'title')).to eq('Api updated task')
    end

    it 'can delete tasks via API', testID: '61684467' do
      task = create_task_on_problem(problem['id'])
      delete_problem_task(problem_id: problem['id'], task_id: task['id'],
                          headers: agent_v2_headers(edit_agent))

      expect(response).to have_http_status(:no_content)
    end

    it 'cannot reorder tasks via API (no reorder_problem_tasks privilege)', testID: '61684470' do
      task1 = create_task_on_problem(problem['id'])

      update_problem_task_sequence(
        problem_id: problem['id'],
        body: { action: 'update', id: task1['id'], stack_rank: 2 },
        headers: agent_cookie_headers(edit_agent)
      )

      expect(response).to have_http_status(:forbidden)
    end

    it 'cannot toggle task dependency via API (no edit_problem_tasks_dependency privilege)', testID: '61684471' do
      create_task_on_problem(problem['id'])

      update_problem_task_dependency(
        problem_id: problem['id'],
        dependency_type: 'fs_dependency',
        retain_completed_tasks: true,
        headers: agent_cookie_headers(edit_agent)
      )

      expect(response).to have_http_status(:forbidden)
    end
  end

  # ── Reorder permission: API reorder via drag-and-drop equivalent ────

  describe 'agent with reorder_problem_tasks permission' do
    let(:reorder_agent) do
      restore_test_context
      agent = create_restricted_agent(
        privilege_list: %w[view_problems manage_problem_tasks reorder_problem_tasks],
        cookie_headers: cookie_headers
      )
      restore_test_context
      user = User.find(agent['id'])
      user.update_column(:active, true)
      user
    end

    let(:problem) { create_problem_for_test }

    it 'can reorder tasks via API (drag-and-drop equivalent)', testID: '61684472' do
      task1 = create_task_on_problem(problem['id'])
      create_task_on_problem(problem['id'])

      update_problem_task_sequence(
        problem_id: problem['id'],
        body: { action: 'update', id: task1['id'], stack_rank: 1 },
        headers: agent_cookie_headers(reorder_agent)
      )

      expect(response).to have_http_status(:ok)
      tasks_json = parse_response_body
      task1_data = tasks_json['tasks']&.find { |t| t['id'] == task1['id'] }
      expect(task1_data).to be_present
    end

    it 'can update individual task stack rank via API', testID: '61684473' do
      task1 = create_task_on_problem(problem['id'])
      create_task_on_problem(problem['id'])

      update_problem_task_sequence(
        problem_id: problem['id'],
        body: { action: 'update', id: task1['id'], stack_rank: 2 },
        headers: agent_cookie_headers(reorder_agent)
      )

      expect(response).to have_http_status(:ok)
      tasks_json = parse_response_body
      task1_data = tasks_json['tasks']&.find { |t| t['id'] == task1['id'] }
      expect(task1_data).to be_present
    end
  end

  # ── Edit sequencing (dependency toggle) permission ──────────────────

  describe 'agent with edit_problem_tasks_dependency permission' do
    let(:dependency_agent) do
      restore_test_context
      agent = create_restricted_agent(
        privilege_list: %w[view_problems manage_problem_tasks reorder_problem_tasks edit_problem_tasks_dependency],
        cookie_headers: cookie_headers
      )
      restore_test_context
      user = User.find(agent['id'])
      user.update_column(:active, true)
      user
    end

    let(:problem) { create_problem_for_test }

    it 'can toggle task dependency via API', testID: '61684474' do
      create_task_on_problem(problem['id'])
      create_task_on_problem(problem['id'])

      update_problem_task_dependency(
        problem_id: problem['id'],
        dependency_type: 'fs_dependency',
        retain_completed_tasks: true,
        headers: agent_cookie_headers(dependency_agent)
      )

      expect(response).to have_http_status(:ok)
      tasks_json = parse_response_body
      expect(tasks_json['tasks']).to be_present
    end
  end
end
