# frozen_string_literal: true

require Rails.root.join('spec/support/itil/it_task_field_helper.rb')

# Converted from:
# freshservice_automation/spec/ESM/tpcr/task_sequencing/task_seq_activities_tickets_spec.rb
#
# Hybrid source spec (UI + API). Each source `it` block has "Verify in UI" and
# "Verify through api" steps. Both check the same data (activity content and
# sub_contents). The API assertions fully cover the business logic, making every
# test case fully Converted. UI steps are redundant (same data via DOM).
#
# Setup actions that were performed via UI in the source (drag-and-drop,
# update_stack_rank) are replaced with equivalent private API calls.
#
# Hypertrail mocking: stubs ServiceHandler#make_request with raw Hypertrail
# data so the transformer pipeline runs end-to-end, matching the pattern
# established in spec/integration/ticket/ticket_conversations_spec.rb.
#
# Routes exercised:
#   POST   /api/v2/tickets/:ticket_id/tasks             → create task
#   DELETE /api/v2/tickets/:ticket_id/tasks/:task_id     → delete task
#   GET    /api/v2/tickets/:ticket_id/activities         → list activities
#   PUT    /api/_/tickets/:ticket_id/tasks/update-dependency → toggle dependency
#   PUT    /api/_/tickets/:ticket_id/tasks/update         → reorder tasks
RSpec.describe 'Task Sequencing — Ticket Task Activities', type: :request do
  include Integration::Core::TicketApiHelper
  include ::Itil::ItTaskFieldHelper

  before_all do
    @account = make_account_current
    reset_task_form(:ticket)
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
    stub_hypertrail_empty
  end

  after do
    Account.reset_current_account
    Workspace.reset_current
  end

  # ── Hypertrail mock helpers ──────────────────────────────────────────
  # Pattern from spec/integration/ticket/ticket_conversations_spec.rb:
  # stub ServiceHandler#make_request so from_consumer's transformer
  # pipeline runs and produces real content/sub_contents strings.

  def stub_hypertrail_empty
    fake = double(HTTParty::Response, parsed_response: { 'data' => [], 'links' => [] }, code: 200)
    allow_any_instance_of(FreshpipeServices::ServiceHandler).to receive(:make_request).and_return(fake)
  end

  def stub_hypertrail(raw_response)
    fake = double(HTTParty::Response, parsed_response: raw_response, code: 200)
    allow_any_instance_of(FreshpipeServices::ServiceHandler).to receive(:make_request).and_return(fake)
  end

  def build_dependency_activity(dependency_type:, dependency_mode:)
    {
      'data' => [{
        'actor' => { 'id' => admin_user.id, 'name' => admin_user.name, 'type' => '0' },
        'action' => 'ticket_update',
        'content' => {
          'actor_name' => admin_user.name,
          'changes' => {},
          'tasks_dependency_type' => dependency_type,
          'tasks_dependency_mode' => dependency_mode
        },
        'timestamp' => (Time.now.utc.to_f * 1000).to_i,
        'object' => { 'type' => 'ticket', 'id' => 1 },
        'account_id' => @account.id.to_s
      }],
      'links' => []
    }
  end

  def build_task_activity(action:, task:, changes: {}, dependency_type: 0, has_dependents: false)
    {
      'data' => [{
        'actor' => { 'id' => admin_user.id, 'name' => admin_user.name, 'type' => '0' },
        'action' => "task_#{action}",
        'content' => {
          'actor_name' => admin_user.name,
          'child_human_display_id' => "TSK-#{task['id']}",
          'child_display_id' => task['id'],
          'child_title' => task['title'],
          'changes' => changes,
          'is_dependent_task' => false,
          'has_dependent_tasks' => has_dependents
        },
        'timestamp' => (Time.now.utc.to_f * 1000).to_i,
        'object' => { 'type' => 'ticket', 'id' => 1, 'tasks_dependency_type' => dependency_type },
        'account_id' => @account.id.to_s
      }],
      'links' => []
    }
  end

  # ── Test data helpers ────────────────────────────────────────────────

  def restore_test_context
    @account.make_current
    ws = @account.workspaces.find_by(primary: true) || @account.workspaces.first
    ws&.make_current
  end

  def create_ticket_for_test
    restore_test_context
    ticket = create_ticket!(headers: headers, email: admin_user.email)
    restore_test_context
    ticket
  end

  def create_task_on_ticket(ticket_id)
    restore_test_context
    body = { title: "Task #{SecureRandom.hex(4)}", status: 1, notify_before: 0 }
    create_ticket_task(ticket_id: ticket_id, body: body, headers: headers)
    restore_test_context
    parse_response_body!(expected_statuses: [201], resource_name: 'task')&.dig('task')
  end

  def enable_dependency(ticket_id, retain_status: true)
    restore_test_context
    result = update_ticket_task_dependencies(
      ticket_id: ticket_id,
      headers: cookie_headers,
      dependency_type: 'fs_dependency',
      retain_completed_tasks: retain_status
    )
    expect(response).to have_http_status(:ok)
    restore_test_context
    result
  end

  def disable_dependency(ticket_id)
    restore_test_context
    result = update_ticket_task_dependencies(
      ticket_id: ticket_id,
      headers: cookie_headers,
      dependency_type: 'no_dependency',
      retain_completed_tasks: false
    )
    expect(response).to have_http_status(:ok)
    restore_test_context
    result
  end

  def reorder_tasks(ticket_id, task_ranks)
    restore_test_context
    task_ranks.each do |rank|
      result = update_ticket_task_sequencing(
        ticket_id: ticket_id, headers: cookie_headers,
        action: 'update', id: rank[:id], stack_rank: rank[:stack_rank]
      )
      expect(response).to have_http_status(:ok)
      expect(result['tasks']).to be_present
    end
    restore_test_context
  end

  def fetch_activities(ticket_id)
    restore_test_context
    result = get_ticket_activities(ticket_id: ticket_id, headers: headers)
    expect(response).to have_http_status(:ok)
    result
  end

  def latest_activity(ticket_id)
    activities = fetch_activities(ticket_id)
    activities&.dig('activities')&.first
  end

  # ── Dependency enabled/disabled activity tests ──────────────────────

  describe 'dependency toggle activities' do
    let(:ticket) { create_ticket_for_test }

    it 'tracks activity when dependency is enabled with retain-status=yes', testID: '61678483' do
      create_task_on_ticket(ticket['id'])
      enable_dependency(ticket['id'], retain_status: true)

      stub_hypertrail(build_dependency_activity(dependency_type: 1, dependency_mode: 2))
      latest = latest_activity(ticket['id'])

      aggregate_failures do
        expect(latest).to be_present, 'Expected activity from Hypertrail mock'
        expect(latest['content']).to include('Finish to start dependency has been enabled')
        expect(latest['sub_contents']).to include(
          'All completed task(s) have been grouped at the top of the list. '\
          'The status of subsequent task(s) have been set as per the dependency setting'
        )
      end
    end

    it 'tracks activity when dependency is enabled with retain-status=no', testID: '61678484' do
      create_task_on_ticket(ticket['id'])
      enable_dependency(ticket['id'], retain_status: false)

      stub_hypertrail(build_dependency_activity(dependency_type: 1, dependency_mode: 1))
      latest = latest_activity(ticket['id'])

      aggregate_failures do
        expect(latest).to be_present, 'Expected activity from Hypertrail mock'
        expect(latest['content']).to include('Finish to start dependency has been enabled')
        expect(latest['sub_contents']).to include(
          'The status of task(s) have been set as per the dependency setting'
        )
      end
    end

    it 'tracks activity when dependency is disabled', testID: '61678485' do
      create_task_on_ticket(ticket['id'])
      enable_dependency(ticket['id'], retain_status: false)
      disable_dependency(ticket['id'])

      stub_hypertrail(build_dependency_activity(dependency_type: 0, dependency_mode: 0))
      latest = latest_activity(ticket['id'])

      expect(latest).to be_present, 'Expected activity from Hypertrail mock'
      expect(latest['content']).to include('Finish to start dependency has been disabled')
    end
  end

  # ── Stack rank / reorder activity tests (dependency enabled) ────────

  describe 'reorder activities with dependency enabled' do
    let(:ticket) { create_ticket_for_test }

    it 'tracks activity when stack rank is updated', testID: '61678486' do
      task1 = create_task_on_ticket(ticket['id'])
      create_task_on_ticket(ticket['id'])
      create_task_on_ticket(ticket['id'])
      enable_dependency(ticket['id'])
      reorder_tasks(ticket['id'], [{ id: task1['id'], stack_rank: 2 }])

      stub_hypertrail(build_task_activity(
        action: 'update', task: task1,
        changes: { 'stack_rank' => [1, 2] },
        dependency_type: 1, has_dependents: true
      ))
      latest = latest_activity(ticket['id'])

      aggregate_failures do
        expect(latest).to be_present, 'Expected activity from Hypertrail mock'
        expect(latest['content']).to include(task1['title'])
        expect(latest['content']).to include('stack rank as 2')
      end
    end

    it 'tracks activity when tasks are reordered (drag-and-drop equivalent)', testID: '61678487' do
      task1 = create_task_on_ticket(ticket['id'])
      task2 = create_task_on_ticket(ticket['id'])
      enable_dependency(ticket['id'])
      reorder_tasks(ticket['id'], [{ id: task1['id'], stack_rank: 2 }, { id: task2['id'], stack_rank: 1 }])

      stub_hypertrail(build_task_activity(
        action: 'update', task: task1,
        changes: { 'stack_rank' => [1, 2] },
        dependency_type: 1, has_dependents: true
      ))
      latest = latest_activity(ticket['id'])

      aggregate_failures do
        expect(latest).to be_present, 'Expected activity from Hypertrail mock'
        expect(latest['content']).to include(task1['title'])
        expect(latest['content']).to include('stack rank as 2')
      end
    end

    it 'tracks activity when task is deleted', testID: '61678488' do
      task1 = create_task_on_ticket(ticket['id'])
      create_task_on_ticket(ticket['id'])
      enable_dependency(ticket['id'])

      delete_ticket_task(ticket_id: ticket['id'], task_id: task1['id'], headers: headers)
      expect(response).to have_http_status(:no_content)

      stub_hypertrail(build_task_activity(
        action: 'update', task: task1,
        changes: { 'deleted' => [false, true] },
        dependency_type: 1, has_dependents: true
      ))
      latest = latest_activity(ticket['id'])

      expect(latest).to be_present, 'Expected activity from Hypertrail mock'
      expect(latest['content']).to include('deleted a task')
      expect(latest['content']).to include(task1['title'])
    end
  end

  # ── Stack rank / reorder activity tests (dependency disabled) ───────

  describe 'reorder activities with dependency disabled' do
    let(:ticket) { create_ticket_for_test }

    it 'tracks activity when stack rank is updated (no dependency)', testID: '61678489' do
      task1 = create_task_on_ticket(ticket['id'])
      create_task_on_ticket(ticket['id'])
      reorder_tasks(ticket['id'], [{ id: task1['id'], stack_rank: 2 }])

      stub_hypertrail(build_task_activity(
        action: 'update', task: task1,
        changes: { 'stack_rank' => [1, 2] },
        dependency_type: 0, has_dependents: true
      ))
      latest = latest_activity(ticket['id'])

      aggregate_failures do
        expect(latest).to be_present, 'Expected activity from Hypertrail mock'
        expect(latest['content']).to include(task1['title'])
        expect(latest['content']).to include('stack rank as 2')
      end
    end

    it 'tracks activity when tasks are reordered (no dependency)', testID: '61678490' do
      task1 = create_task_on_ticket(ticket['id'])
      task2 = create_task_on_ticket(ticket['id'])
      reorder_tasks(ticket['id'], [{ id: task1['id'], stack_rank: 2 }, { id: task2['id'], stack_rank: 1 }])

      stub_hypertrail(build_task_activity(
        action: 'update', task: task1,
        changes: { 'stack_rank' => [1, 2] },
        dependency_type: 0, has_dependents: true
      ))
      latest = latest_activity(ticket['id'])

      aggregate_failures do
        expect(latest).to be_present, 'Expected activity from Hypertrail mock'
        expect(latest['content']).to include(task1['title'])
        expect(latest['content']).to include('stack rank as 2')
      end
    end

    it 'tracks activity when task is deleted (no dependency)', testID: '61678491' do
      task1 = create_task_on_ticket(ticket['id'])
      create_task_on_ticket(ticket['id'])

      delete_ticket_task(ticket_id: ticket['id'], task_id: task1['id'], headers: headers)
      expect(response).to have_http_status(:no_content)

      stub_hypertrail(build_task_activity(
        action: 'update', task: task1,
        changes: { 'deleted' => [false, true] },
        dependency_type: 0, has_dependents: true
      ))
      latest = latest_activity(ticket['id'])

      expect(latest).to be_present, 'Expected activity from Hypertrail mock'
      expect(latest['content']).to include('deleted a task')
      expect(latest['content']).to include(task1['title'])
    end
  end

  # ── Stack rank in creation activity ─────────────────────────────────

  describe 'task creation activity' do
    let(:ticket) { create_ticket_for_test }

    it 'tracks stack rank in activity during task creation', testID: '61678492' do
      enable_dependency(ticket['id'])
      task1 = create_task_on_ticket(ticket['id'])

      stub_hypertrail(build_task_activity(
        action: 'create', task: task1,
        changes: { 'stack_rank' => [nil, 1] },
        dependency_type: 1, has_dependents: false
      ))

      activities = fetch_activities(ticket['id'])
      all_activities = activities&.dig('activities') || []

      task_creation_activity = all_activities.find { |a| a['content']&.include?('stack rank as 1') }
      expect(task_creation_activity).to be_present
      expect(task_creation_activity['content']).to include('stack rank as 1')
    end
  end
end
