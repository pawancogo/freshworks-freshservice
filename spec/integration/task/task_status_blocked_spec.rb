# frozen_string_literal: true

require 'integration_spec_helper'
require Rails.root.join('spec/support/itil/it_task_field_helper.rb')

# Converted from freshservice_automation/spec/ESM/API_V2/task/task_status_blocked_spec.rb
#
# Source testIDs: 61675920, 61675921, 61675922, 61675923, 61675924, 61675925,
#                 61675926, 61675927, 61675928, 61675929, 61675930, 61675931
# All 12 step-level testIDs converted — one explicit `it` block per testID.

RSpec.describe 'Task Blocked Status (status=4) across ITIL modules', type: :request do
  include Integration::Core::TicketApiHelper
  include Integration::Core::ChangesApiHelper
  include Integration::Core::ProblemApiHelper
  include Integration::Core::ReleasesApiHelper
  include Itil::ItTaskFieldHelper

  before_all do
    @account = make_account_current
  end

  let_it_be(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }

  let(:headers) do
    {
      'Authorization' => generate_authorization_header(admin_user),
      'Content-Type' => 'application/json'
    }
  end

  # Reset each module's task form to default fields so we are not order-dependent on
  # other integration specs that add required custom fields (e.g. multiselect
  # "setup_…" keys), which would make create_task return 4xx "It should be of type Array".
  before do
    @account.make_current
    Itil::ItTaskFieldHelper::TASKABLE_MODULES.each { |mod| reset_task_form(mod) }
  end

  def planned_dates
    {
      planned_start_date: Time.current.utc.iso8601,
      planned_end_date: (Time.current + 6.hours).utc.iso8601
    }
  end

  def task_body(title_prefix, status: 4)
    {
      title: "#{title_prefix} #{SecureRandom.hex(4)}",
      description: 'test',
      status: status,
      notify_before: 0
    }
  end

  def response_debug_message
    -> { "response.body:\n#{response.body}" }
  end

  # ════════════════════════════════════════════════════════════════
  #  TICKET
  # ════════════════════════════════════════════════════════════════

  describe 'Ticket tasks' do
    it 'creates a task with blocked status', testID: '61675920' do
      ticket = create_ticket!(headers: headers, email: "task_#{SecureRandom.hex(4)}@example.com")
      body = task_body('Blocked task')

      json = create_ticket_task(ticket_id: ticket['id'], body: body, headers: headers)

      aggregate_failures do
        expect(response).to have_http_status(:created), response_debug_message
        expect(json.dig('task', 'status')).to eq(4)
      end
    end

    it 'updates a task to blocked status', testID: '61675921' do
      ticket = create_ticket!(headers: headers, email: "task_#{SecureRandom.hex(4)}@example.com")
      create_body = task_body('Open task to update', status: 2)

      created = create_ticket_task(ticket_id: ticket['id'], body: create_body, headers: headers)
      expect(response).to have_http_status(:created), response_debug_message
      task_id = created.dig('task', 'id')

      json = update_ticket_task(ticket_id: ticket['id'], task_id: task_id, body: { status: 4 }, headers: headers)

      aggregate_failures do
        expect(response).to have_http_status(:ok), response_debug_message
        expect(json.dig('task', 'status')).to eq(4)
      end
    end

    it 'lists all tasks and verifies blocked status', testID: '61675922' do
      ticket = create_ticket!(headers: headers, email: "task_#{SecureRandom.hex(4)}@example.com")

      blocked = create_ticket_task(ticket_id: ticket['id'], body: task_body('Blocked for list'), headers: headers)
      expect(response).to have_http_status(:created), response_debug_message
      blocked_id = blocked.dig('task', 'id')

      open_task = create_ticket_task(ticket_id: ticket['id'], body: task_body('Open for update', status: 2), headers: headers)
      expect(response).to have_http_status(:created), response_debug_message
      open_id = open_task.dig('task', 'id')
      update_ticket_task(ticket_id: ticket['id'], task_id: open_id, body: { status: 4 }, headers: headers)
      expect(response).to have_http_status(:ok), response_debug_message

      json = list_ticket_tasks(ticket_id: ticket['id'], headers: headers.except('Content-Type'))

      aggregate_failures do
        expect(response).to have_http_status(:ok), response_debug_message
        tasks = json['tasks']
        expect(tasks).to be_an(Array)
        listed_ids = tasks.map { |t| t['id'] }
        expect(listed_ids).to include(blocked_id)
        expect(listed_ids).to include(open_id)
        tasks.select { |t| [blocked_id, open_id].include?(t['id']) }.each do |t|
          expect(t['status']).to eq(4)
        end
      end
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  PROBLEM
  # ════════════════════════════════════════════════════════════════

  describe 'Problem tasks' do
    it 'creates a task with blocked status', testID: '61675923' do
      problem = create_problem!(headers: headers, requester_id: admin_user.id)
      body = task_body('Blocked task')

      json = create_problem_task(problem_id: problem['id'], body: body, headers: headers)

      aggregate_failures do
        expect(response).to have_http_status(:created), response_debug_message
        expect(json.dig('task', 'status')).to eq(4)
      end
    end

    it 'updates a task to blocked status', testID: '61675924' do
      problem = create_problem!(headers: headers, requester_id: admin_user.id)
      create_body = task_body('Open task to update', status: 2)

      created = create_problem_task(problem_id: problem['id'], body: create_body, headers: headers)
      expect(response).to have_http_status(:created), response_debug_message
      task_id = created.dig('task', 'id')

      json = update_problem_task(problem_id: problem['id'], task_id: task_id, body: { status: 4 }, headers: headers)

      aggregate_failures do
        expect(response).to have_http_status(:ok), response_debug_message
        expect(json.dig('task', 'status')).to eq(4)
      end
    end

    it 'lists all tasks and verifies blocked status', testID: '61675925' do
      problem = create_problem!(headers: headers, requester_id: admin_user.id)

      blocked = create_problem_task(problem_id: problem['id'], body: task_body('Blocked for list'), headers: headers)
      expect(response).to have_http_status(:created), response_debug_message
      blocked_id = blocked.dig('task', 'id')

      open_task = create_problem_task(problem_id: problem['id'], body: task_body('Open for update', status: 2), headers: headers)
      expect(response).to have_http_status(:created), response_debug_message
      open_id = open_task.dig('task', 'id')
      update_problem_task(problem_id: problem['id'], task_id: open_id, body: { status: 4 }, headers: headers)
      expect(response).to have_http_status(:ok), response_debug_message

      json = list_problem_tasks(problem_id: problem['id'], headers: headers.except('Content-Type'))

      aggregate_failures do
        expect(response).to have_http_status(:ok), response_debug_message
        tasks = json['tasks']
        expect(tasks).to be_an(Array)
        listed_ids = tasks.map { |t| t['id'] }
        expect(listed_ids).to include(blocked_id)
        expect(listed_ids).to include(open_id)
        tasks.select { |t| [blocked_id, open_id].include?(t['id']) }.each do |t|
          expect(t['status']).to eq(4)
        end
      end
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  CHANGE
  # ════════════════════════════════════════════════════════════════

  describe 'Change tasks' do
    it 'creates a task with blocked status', testID: '61675926' do
      change = create_change!(headers: headers, **planned_dates.merge(requester_id: admin_user.id))
      body = task_body('Blocked task')

      json = create_change_task(change_id: change['id'], body: body, headers: headers)

      aggregate_failures do
        expect(response).to have_http_status(:created), response_debug_message
        expect(json.dig('task', 'status')).to eq(4)
      end
    end

    it 'updates a task to blocked status', testID: '61675927' do
      change = create_change!(headers: headers, **planned_dates.merge(requester_id: admin_user.id))
      create_body = task_body('Open task to update', status: 2)

      created = create_change_task(change_id: change['id'], body: create_body, headers: headers)
      expect(response).to have_http_status(:created), response_debug_message
      task_id = created.dig('task', 'id')

      json = update_change_task(change_id: change['id'], task_id: task_id, body: { status: 4 }, headers: headers)

      aggregate_failures do
        expect(response).to have_http_status(:ok), response_debug_message
        expect(json.dig('task', 'status')).to eq(4)
      end
    end

    it 'lists all tasks and verifies blocked status', testID: '61675928' do
      change = create_change!(headers: headers, **planned_dates.merge(requester_id: admin_user.id))

      blocked = create_change_task(change_id: change['id'], body: task_body('Blocked for list'), headers: headers)
      expect(response).to have_http_status(:created), response_debug_message
      blocked_id = blocked.dig('task', 'id')

      open_task = create_change_task(change_id: change['id'], body: task_body('Open for update', status: 2), headers: headers)
      expect(response).to have_http_status(:created), response_debug_message
      open_id = open_task.dig('task', 'id')
      update_change_task(change_id: change['id'], task_id: open_id, body: { status: 4 }, headers: headers)
      expect(response).to have_http_status(:ok), response_debug_message

      json = list_change_tasks(change_id: change['id'], headers: headers.except('Content-Type'))

      aggregate_failures do
        expect(response).to have_http_status(:ok), response_debug_message
        tasks = json['tasks']
        expect(tasks).to be_an(Array)
        listed_ids = tasks.map { |t| t['id'] }
        expect(listed_ids).to include(blocked_id)
        expect(listed_ids).to include(open_id)
        tasks.select { |t| [blocked_id, open_id].include?(t['id']) }.each do |t|
          expect(t['status']).to eq(4)
        end
      end
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  RELEASE
  # ════════════════════════════════════════════════════════════════

  describe 'Release tasks' do
    it 'creates a task with blocked status', testID: '61675929' do
      release = create_release!(headers: headers, **planned_dates)
      body = task_body('Blocked task')

      json = create_release_task(release_id: release['id'], body: body, headers: headers)

      aggregate_failures do
        expect(response).to have_http_status(:created), response_debug_message
        expect(json.dig('task', 'status')).to eq(4)
      end
    end

    it 'updates a task to blocked status', testID: '61675930' do
      release = create_release!(headers: headers, **planned_dates)
      create_body = task_body('Open task to update', status: 2)

      created = create_release_task(release_id: release['id'], body: create_body, headers: headers)
      expect(response).to have_http_status(:created), response_debug_message
      task_id = created.dig('task', 'id')

      json = update_release_task(release_id: release['id'], task_id: task_id, body: { status: 4 }, headers: headers)

      aggregate_failures do
        expect(response).to have_http_status(:ok), response_debug_message
        expect(json.dig('task', 'status')).to eq(4)
      end
    end

    it 'lists all tasks and verifies blocked status', testID: '61675931' do
      release = create_release!(headers: headers, **planned_dates)

      blocked = create_release_task(release_id: release['id'], body: task_body('Blocked for list'), headers: headers)
      expect(response).to have_http_status(:created), response_debug_message
      blocked_id = blocked.dig('task', 'id')

      open_task = create_release_task(release_id: release['id'], body: task_body('Open for update', status: 2), headers: headers)
      expect(response).to have_http_status(:created), response_debug_message
      open_id = open_task.dig('task', 'id')
      update_release_task(release_id: release['id'], task_id: open_id, body: { status: 4 }, headers: headers)
      expect(response).to have_http_status(:ok), response_debug_message

      json = list_release_tasks(release_id: release['id'], headers: headers.except('Content-Type'))

      aggregate_failures do
        expect(response).to have_http_status(:ok), response_debug_message
        tasks = json['tasks']
        expect(tasks).to be_an(Array)
        listed_ids = tasks.map { |t| t['id'] }
        expect(listed_ids).to include(blocked_id)
        expect(listed_ids).to include(open_id)
        tasks.select { |t| [blocked_id, open_id].include?(t['id']) }.each do |t|
          expect(t['status']).to eq(4)
        end
      end
    end
  end
end
