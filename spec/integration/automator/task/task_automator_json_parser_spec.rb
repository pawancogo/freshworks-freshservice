# frozen_string_literal: true

# Source: freshservice_automation/spec/ESM/Automators/task/esm_task_json_parser_spec.rb
#
# Verifies the JSON Parser node executes inside Task Automator workflows
# bound to each task parent type (ticket, problem, change, release):
# the parser extracts values from a JSON payload and the action node
# substitutes those values via {{P1.root.<path>}} placeholders into a
# note that is added to the parent record by the workflow.
#
# Source spec used Selenium to read the parent record's notes/activities
# panel; here the same data is read via the public/private API surface
# (/api/v2/<parent>/:id/notes, /api/_/<parent>/:id/activities), and the
# workflow runs synchronously via Sidekiq::Testing.inline!.

RSpec.describe 'Admin Task Automators - JSON Parser', type: :request do
  include Integration::Core::TicketApiHelper
  include Integration::Core::ProblemApiHelper
  include Integration::Core::ChangesApiHelper
  include Integration::Core::ReleasesApiHelper
  include Integration::Automator::TaskAutomatorApiHelper

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }

  let(:api_headers) do
    {
      'Authorization' => generate_authorization_header(admin_user),
      'Content-Type' => 'application/json'
    }
  end

  # Static asset-shaped JSON used as the parser source. Source spec created
  # an actual asset to harvest its JSON; we use a fixed shape so the
  # placeholder→value mapping is deterministic and the spec doesn't depend
  # on asset/CMDB plumbing.
  let(:parser_source_payload) do
    {
      'asset' => {
        'id' => 1001,
        'display_id' => 1001,
        'name' => 'JSON Parser Test Asset',
        'description' => 'JSON parser fixture asset',
        'asset_type_id' => 25,
        'impact' => 'low',
        'usage_type' => 'permanent',
        'asset_tag' => 'JP-ASSET-001',
        'created_at' => '2024-01-01T00:00:00Z',
        'updated_at' => '2024-01-02T00:00:00Z',
        'discovery_enabled' => false
      }
    }
  end

  # Parser output schema mirroring source spec, restricted to the fields
  # the test asserts on. Each entry maps a JSON path to a parser variable.
  let(:parser_output_schema) do
    [{
      'n' => 'root', 't' => 0, 'p' => '$', 'id' => 0,
      'c' => [{
        'n' => 'asset', 't' => 1, 'p' => '$.asset', 'id' => 0,
        'c' => [
          { 'n' => 'id',                 't' => 5, 'p' => '$.asset.id',                 'id' => 1,  'c' => [] },
          { 'n' => 'display_id',         't' => 5, 'p' => '$.asset.display_id',         'id' => 2,  'c' => [] },
          { 'n' => 'name',               't' => 0, 'p' => '$.asset.name',               'id' => 3,  'c' => [] },
          { 'n' => 'description',        't' => 0, 'p' => '$.asset.description',        'id' => 4,  'c' => [] },
          { 'n' => 'asset_type_id',      't' => 5, 'p' => '$.asset.asset_type_id',      'id' => 5,  'c' => [] },
          { 'n' => 'impact',             't' => 0, 'p' => '$.asset.impact',             'id' => 6,  'c' => [] },
          { 'n' => 'usage_type',         't' => 0, 'p' => '$.asset.usage_type',         'id' => 7,  'c' => [] },
          { 'n' => 'asset_tag',          't' => 0, 'p' => '$.asset.asset_tag',          'id' => 8,  'c' => [] },
          { 'n' => 'created_at',         't' => 0, 'p' => '$.asset.created_at',         'id' => 9,  'c' => [] },
          { 'n' => 'updated_at',         't' => 0, 'p' => '$.asset.updated_at',         'id' => 10, 'c' => [] },
          { 'n' => 'discovery_enabled',  't' => 6, 'p' => '$.asset.discovery_enabled',  'id' => 11, 'c' => [] }
        ]
      }]
    }]
  end

  # Asset fields whose presence we assert in the parent's note after the
  # workflow's add_note action runs.
  let(:assertable_asset_fields) do
    %w[display_id name description asset_type_id impact asset_tag created_at updated_at discovery_enabled]
  end

  # Note HTML carrying placeholders for every asset field. The condition
  # node guards on root.asset.name being non-empty, so this branch always
  # fires for parser_source_payload above.
  let(:note_action_html) do
    '<p>Parser node values :</p>' \
      '<p>{{P1.root.asset.id}}</p>' \
      '<p>{{P1.root.asset.display_id}}</p>' \
      '<p>{{P1.root.asset.name}}</p>' \
      '<p>{{P1.root.asset.description}}</p>' \
      '<p>{{P1.root.asset.asset_type_id}}</p>' \
      '<p>{{P1.root.asset.impact}}</p>' \
      '<p>{{P1.root.asset.usage_type}}</p>' \
      '<p>{{P1.root.asset.asset_tag}}</p>' \
      '<p>{{P1.root.asset.created_at}}</p>' \
      '<p>{{P1.root.asset.updated_at}}</p>' \
      '<p>{{P1.root.asset.discovery_enabled}}</p>'
  end

  let(:parser_node_data) do
    {
      source: parser_source_payload.to_json,
      json_payload: parser_source_payload,
      title: 'Parser node',
      output_data: parser_output_schema,
      label_id: '1'
    }
  end

  let(:parser_condition_data) do
    {
      any: [{
        evaluate_on: '50001',
        name: 'root.asset.name',
        parent_type: 'parser',
        parent_value: '50001',
        multilevel_key: 'P1 - Parser node',
        multilevel_label: 'P1.root.asset.name',
        operator: 'is_not_empty'
      }]
    }
  end

  # Stub a minimal task status field so the workflow executor's
  # task_statuses_from_cache lookup never returns nil.choices.
  let(:task_status_field_double) do
    status_choices = [
      double('status_choice', id: 1, active?: true),
      double('status_choice', id: 2, active?: true),
      double('status_choice', id: 3, active?: true)
    ]
    double('task_status_field',
      name: 'status',
      custom: false,
      dom_type: 'dropdown',
      field_type: 'default',
      choices: status_choices)
  end

  before do
    make_account_current do
      enable_feature(:workflow)
    end
    headers['HTTP_COOKIE'] = generate_cookie(admin_user)
    headers['Content-Type'] = 'application/x-www-form-urlencoded'

    @created_workflow_ids = []
    @er_system_events_was_enabled = Account.current.er_system_events?
    @er_subflows_was_enabled = Account.current.er_subflows?
    @er_wf_exec_was_enabled = Account.current.er_wf_execution_job_id?
    Account.current.enable_er_system_events! unless @er_system_events_was_enabled
    # Parser nodes execute only under the V2 WorkflowExecutor path
    # (NodeExecutorFactory with ParserExecutor); the legacy
    # ProcessExecution branch silently skips them. er_subflows and
    # er_wf_execution_job_id together select the V2 path.
    Account.current.enable_er_subflows! unless @er_subflows_was_enabled
    Account.current.enable_er_wf_execution_job_id! unless @er_wf_exec_was_enabled
    allow_any_instance_of(Itil::ItTaskForm).to receive(:fields).and_return([])
    allow_any_instance_of(Account).to receive(:task_fields_from_cache).and_return([task_status_field_double])
    # Sidekiq inline drops tenant context between jobs; rebind it before
    # the workflow executor reads Account.current / ActsAsTenant.
    allow_any_instance_of(Workflow::ProcessExecution).to receive(:perform).and_wrap_original do |method, args|
      args = args.with_indifferent_access if args.is_a?(Hash)
      account_id = args[:account_id]
      if account_id.present?
        Sharding.select_shard_of(account_id) do
          account = Account.fetch_by_id(account_id)
          account.make_current
          ActsAsTenant.current_tenant = account
          method.call(args)
        end
      else
        make_account_current do |account|
          ActsAsTenant.current_tenant = account
          method.call(args)
        end
      end
    end
  end

  after do
    make_account_current do
      Array(@created_workflow_ids).each do |wf_id|
        Account.current.all_workflows.where(id: wf_id).destroy_all
      end
      Account.current.clear_er_system_events! unless @er_system_events_was_enabled
      Account.current.clear_er_subflows! unless @er_subflows_was_enabled
      Account.current.clear_er_wf_execution_job_id! unless @er_wf_exec_was_enabled
      disable_feature(:workflow)
    end
  end

  # Build & publish a Task Automator with: event → JSON parser → condition
  # → add_note action, scoped to a specific task parent type. Returns the
  # workflow id and registers it for after-test cleanup.
  def build_json_parser_workflow!(task_parent_id:, name:, note_target:, workspace_id:)
    workflow_id, token = create_workflow_with_event(workspace_id, name, task_parent_id)
    token = append_parser_node(workspace_id, workflow_id, token)
    token = append_parser_condition(workspace_id, workflow_id, token)
    token = append_note_action(workspace_id, workflow_id, token, note_target)
    publish_workflow(workspace_id, workflow_id, token)
    @created_workflow_ids << workflow_id
    workflow_id
  end

  def create_workflow_with_event(workspace_id, name, task_parent_id)
    create_task_workflow(
      workspace_id: workspace_id, name: name,
      description: name, task_parent_id: task_parent_id, headers: headers
    )
    create_json = parse_response_body!(expected_statuses: [200], resource_name: 'task_automator')
    workflow_id = create_json['item']['id']
    add_task_workflow_event(
      workspace_id: workspace_id, workflow_id: workflow_id, token: create_json['token'],
      data: { performer: { type: '3' }, events: [{ name: 'task_action', value: 'create' }] },
      label: 'Task is created', headers: headers
    )
    [workflow_id, parse_response_body!(expected_statuses: [200], resource_name: 'task_automator_event')['token']]
  end

  def append_parser_node(workspace_id, workflow_id, token)
    add_task_workflow_node(
      workspace_id: workspace_id, workflow_id: workflow_id, token: token,
      data: parser_node_data, label: 'JSON parser node',
      wf_node: 50_001, col: 2, prev_node_id: 1, headers: headers
    )
    parse_response_body!(expected_statuses: [200], resource_name: 'task_automator_parser')['token']
  end

  def append_parser_condition(workspace_id, workflow_id, token)
    add_task_workflow_node(
      workspace_id: workspace_id, workflow_id: workflow_id, token: token,
      data: parser_condition_data, label: 'Parser condition',
      wf_node: 20_001, col: 3, prev_node_id: 50_001, headers: headers
    )
    parse_response_body!(expected_statuses: [200], resource_name: 'task_automator_condition')['token']
  end

  def append_note_action(workspace_id, workflow_id, token, note_target)
    note_action = {
      target: note_target,
      actions: [{ name: 'add_note', body_html_add_note0: note_action_html, identity: 'add_note0' }]
    }
    add_task_workflow_node(
      workspace_id: workspace_id, workflow_id: workflow_id, token: token,
      data: note_action, label: 'Add parsed note',
      wf_node: 40_001, col: 4, prev_node_id: 20_001, prev_node_condition: 1, headers: headers
    )
    parse_response_body!(expected_statuses: [200], resource_name: 'task_automator_action')['token']
  end

  def publish_workflow(workspace_id, workflow_id, token)
    activate_task_workflow(workspace_id: workspace_id, workflow_id: workflow_id, token: token, headers: headers)
    parse_response_body!(expected_statuses: [200], resource_name: 'task_automator_publish')
  end

  # Concatenate every note body returned by the listing endpoint into a
  # single haystack string for `include` matchers.
  def collected_note_text(notes_envelope)
    Array(notes_envelope['conversations'] || notes_envelope['notes']).map do |note|
      [note['body_text'], note['body']].compact.join(' ')
    end.join("\n")
  end

  it 'JSON parser workflow with parent ticket adds a note containing every parsed asset field',
     testID: '61664510' do
    workspace_id = nil
    make_account_current do
      workspace_id = Account.current.workspaces.first.display_id
      build_json_parser_workflow!(
        task_parent_id: Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:ticket],
        name: 'task_automator_json_parser_ticket', note_target: 'parent_ticket',
        workspace_id: workspace_id
      )
    end

    Sidekiq::Testing.inline! do
      create_ticket(
        subject: 'JSON parser ticket', description: 'parent ticket for parser test',
        email: admin_user.email, priority: 1, status: 2, headers: api_headers
      )
    end
    expect(response).to have_http_status(:created),
      "ticket create failed: #{response.status}: #{response.body}"
    ticket_id = JSON.parse(response.body).dig('ticket', 'id')

    Sidekiq::Testing.inline! do
      create_ticket_task(
        ticket_id: ticket_id,
        body: { title: 'Trigger task', description: 'Triggers JSON parser workflow' },
        headers: api_headers
      )
    end
    expect(response).to have_http_status(:created),
      "task create failed: #{response.status}: #{response.body}"

    notes = list_ticket_conversations(ticket_id: ticket_id, headers: api_headers)
    expect(response).to have_http_status(:ok)
    haystack = collected_note_text(notes)
    aggregate_failures 'parsed note placeholders' do
      assertable_asset_fields.each do |field|
        expect(haystack).to include(parser_source_payload['asset'][field].to_s),
          "expected parsed #{field} (#{parser_source_payload['asset'][field]}) in note text"
      end
    end
  end

  it 'JSON parser workflow with parent problem adds a note containing every parsed asset field',
     testID: '61664511' do
    workspace_id = nil
    make_account_current do
      workspace_id = Account.current.workspaces.first.display_id
      build_json_parser_workflow!(
        task_parent_id: Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:problem],
        name: 'task_automator_json_parser_problem', note_target: 'parent_problem',
        workspace_id: workspace_id
      )
    end

    create_problem(
      subject: 'JSON parser problem', description: 'parent problem for parser test',
      requester_id: admin_user.id, priority: 1, status: 1, impact: 1,
      headers: api_headers
    )
    expect(response).to have_http_status(:created),
      "problem create failed: #{response.status}: #{response.body}"
    problem_id = JSON.parse(response.body).dig('problem', 'id')

    Sidekiq::Testing.inline! do
      create_problem_task(
        problem_id: problem_id,
        body: { title: 'Trigger task', description: 'Triggers JSON parser workflow' },
        headers: api_headers
      )
    end
    expect(response).to have_http_status(:created),
      "task create failed: #{response.status}: #{response.body}"

    notes = list_problem_notes(problem_id: problem_id, headers: api_headers)
    expect(response).to have_http_status(:ok)
    haystack = collected_note_text(notes)
    aggregate_failures 'parsed note placeholders' do
      assertable_asset_fields.each do |field|
        expect(haystack).to include(parser_source_payload['asset'][field].to_s),
          "expected parsed #{field} (#{parser_source_payload['asset'][field]}) in note text"
      end
    end
  end

  it 'JSON parser workflow with parent change adds a note containing every parsed asset field',
     testID: '61664512' do
    workspace_id = nil
    make_account_current do
      workspace_id = Account.current.workspaces.first.display_id
      build_json_parser_workflow!(
        task_parent_id: Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:change],
        name: 'task_automator_json_parser_change', note_target: 'parent_change',
        workspace_id: workspace_id
      )
    end

    create_change(
      subject: 'JSON parser change', description: '<p>parent change for parser test</p>',
      requester_id: admin_user.id, priority: 1, status: 1, impact: 1, risk: 1, change_type: 1,
      planned_start_date: 1.day.from_now.iso8601, planned_end_date: 3.days.from_now.iso8601,
      headers: api_headers
    )
    expect(response).to have_http_status(:created),
      "change create failed: #{response.status}: #{response.body}"
    change_id = JSON.parse(response.body).dig('change', 'id')

    Sidekiq::Testing.inline! do
      create_change_task(
        change_id: change_id,
        body: { title: 'Trigger task', description: 'Triggers JSON parser workflow' },
        headers: api_headers
      )
    end
    expect(response).to have_http_status(:created),
      "task create failed: #{response.status}: #{response.body}"

    notes = list_change_notes(change_id: change_id, headers: api_headers)
    expect(response).to have_http_status(:ok)
    haystack = collected_note_text(notes)
    aggregate_failures 'parsed note placeholders' do
      assertable_asset_fields.each do |field|
        expect(haystack).to include(parser_source_payload['asset'][field].to_s),
          "expected parsed #{field} (#{parser_source_payload['asset'][field]}) in note text"
      end
    end
  end

  it 'JSON parser workflow with parent release adds a note containing every parsed asset field',
     testID: '61664513' do
    workspace_id = nil
    make_account_current do
      workspace_id = Account.current.workspaces.first.display_id
      build_json_parser_workflow!(
        task_parent_id: Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:release],
        name: 'task_automator_json_parser_release', note_target: 'parent_release',
        workspace_id: workspace_id
      )
    end

    create_release(
      subject: 'JSON parser release', priority: 1, status: 1, release_type: 1,
      planned_start_date: 1.day.from_now.iso8601, planned_end_date: 3.days.from_now.iso8601,
      headers: api_headers
    )
    expect(response).to have_http_status(:created),
      "release create failed: #{response.status}: #{response.body}"
    release_id = JSON.parse(response.body).dig('release', 'id')

    Sidekiq::Testing.inline! do
      create_release_task(
        release_id: release_id,
        body: { title: 'Trigger task', description: 'Triggers JSON parser workflow' },
        headers: api_headers
      )
    end
    expect(response).to have_http_status(:created),
      "task create failed: #{response.status}: #{response.body}"

    notes = list_release_notes(release_id: release_id, headers: api_headers)
    expect(response).to have_http_status(:ok)
    haystack = collected_note_text(notes)
    aggregate_failures 'parsed note placeholders' do
      assertable_asset_fields.each do |field|
        expect(haystack).to include(parser_source_payload['asset'][field].to_s),
          "expected parsed #{field} (#{parser_source_payload['asset'][field]}) in note text"
      end
    end
  end
end
