# frozen_string_literal: true

RSpec.describe 'Task Automators with parent conditions', type: :request do
  include Integration::Core::TicketApiHelper
  include Integration::Core::ProblemApiHelper
  include Integration::Core::ChangesApiHelper
  include Integration::Core::ReleasesApiHelper
  include Integration::Automator::TaskAutomatorApiHelper

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }

  before do
    make_account_current do
      enable_feature(:workflow)
      disable_priority_matrix_for_all_workspaces!
    end
    headers['HTTP_COOKIE'] = generate_cookie(admin_user)
    headers['Content-Type'] = 'application/x-www-form-urlencoded'
  end

  after do
    make_account_current do
      restore_priority_matrix_state!
      disable_feature(:workflow)
    end
  end

  # The priority_matrix feature rewrites ticket.priority from the
  # urgency_impact mapping at save time (see
  # components/ticket/app/models/helpdesk/ticket/itil_ticket.rb), which
  # would override the explicit `priority: :urgent` we post. The upstream
  # ESM automation suite disables the matrix before running these scenarios
  # (esm_task_automator_parent_condition_spec.rb); we preserve that by
  # toggling it off per-example and restoring the original state afterwards.
  def disable_priority_matrix_for_all_workspaces!
    @priority_matrix_prior_state ||= {}
    Account.current.workspaces.each do |workspace|
      matrix = workspace.priority_matrix
      next unless matrix

      @priority_matrix_prior_state[workspace.display_id] = matrix.enabled
      matrix.update_column(:enabled, false) if matrix.enabled
    end
  end

  def restore_priority_matrix_state!
    return if @priority_matrix_prior_state.blank?

    Account.current.workspaces.each do |workspace|
      prior = @priority_matrix_prior_state[workspace.display_id]
      next if prior.nil?

      matrix = workspace.priority_matrix
      matrix&.update_column(:enabled, prior)
    end
  end

  after(:each) do
    make_account_current do
      Array(@created_workflow_ids).each do |wf_id|
        Account.current.all_workflows.where(id: wf_id).destroy_all
      end
    end
  end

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

  let(:api_headers) do
    {
      'Authorization' => generate_authorization_header(admin_user),
      'Content-Type' => 'application/json'
    }
  end

  shared_context 'task automator stubs' do
    before do
      @created_workflow_ids = []
      @er_system_events_was_enabled = Account.current.er_system_events?
      Account.current.enable_er_system_events! unless @er_system_events_was_enabled
      allow_any_instance_of(Itil::ItTaskForm).to receive(:fields).and_return([])
      allow_any_instance_of(Account).to receive(:task_fields_from_cache).and_return([task_status_field_double])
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
        Account.current.clear_er_system_events! unless @er_system_events_was_enabled
      end
    end
  end

  shared_examples 'parent ticket condition workflow' do
    include_context 'task automator stubs'

    it 'runs task workflow action when parent ticket matches condition',
       testID: %w[61633886 61633887 61633888] do
      task_parent_id = Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:ticket]

      make_account_current do
        workspace_id = Account.current.workspaces.first.display_id

        task_created_event = {
          performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s },
          events: [{ name: 'task_action', value: 'create' }]
        }
        parent_ticket_condition = {
          all: [{
            evaluate_on: 'ticket',
            name: 'priority',
            operator: 'is',
            value: Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN[:urgent].to_s,
            parent_value: '',
            multilevel_key: 'Ticket Fields',
            multilevel_label: 'Ticket Fields.Priority'
          }]
        }
        set_status_action = { target: 'task', actions: [{ name: 'status', value: '2' }] }

        wf_id = task_workflow_builder(
          workspace_id: workspace_id, name: 'parent_ticket_cond_wf',
          task_parent_id: task_parent_id, headers: headers
        ).on_event(task_created_event)
         .with_condition(parent_ticket_condition)
         .then_action(set_status_action)
         .publish!
        @created_workflow_ids << wf_id
      end

      Sidekiq::Testing.inline! do
        create_ticket(
          subject: 'Urgent ticket for parent condition test',
          description: 'Ticket with urgent priority to test parent condition',
          email: admin_user.email,
          priority: Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN[:urgent],
          status: 2,
          headers: api_headers
        )
      end

      expect(response).to have_http_status(:created),
        "ticket create failed: #{response.status}: #{response.body}"
      ticket_json = JSON.parse(response.body)
      ticket_id = ticket_json.dig('ticket', 'id')
      expect(ticket_id).to be_present

      task_body = { title: 'Task on urgent ticket', description: 'Should trigger parent condition workflow' }
      Sidekiq::Testing.inline! do
        create_ticket_task(ticket_id: ticket_id, body: task_body, headers: api_headers)
      end
      expect(response).to have_http_status(:created),
        "task create failed: #{response.status}: #{response.body}"
      task_json = JSON.parse(response.body)
      task_id = task_json.dig('task', 'id')

      get_ticket(ticket_id: ticket_id, headers: api_headers)
      expect(response).to have_http_status(:ok)
      ticket_detail = JSON.parse(response.body)
      expect(ticket_detail.dig('ticket', 'priority')).to eq(Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN[:urgent])
      expect(ticket_detail.dig('ticket', 'subject')).to eq('Urgent ticket for parent condition test')

      list_ticket_conversations(ticket_id: ticket_id, headers: api_headers)
      expect(response).to have_http_status(:ok)

      get_ticket_task(ticket_id: ticket_id, task_id: task_id, headers: api_headers)
      expect(response).to have_http_status(:ok)
      fetched_task = JSON.parse(response.body)
      expect(fetched_task.dig('task', 'status')).to eq(2),
        "Expected task status 2 (In Progress) but got #{fetched_task.dig('task', 'status')}"
    end
  end

  shared_examples 'parent problem condition workflow' do
    include_context 'task automator stubs'

    it 'runs task workflow action when parent problem matches condition',
       testID: %w[61633889 61633890 61633891] do
      task_parent_id = Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:problem]

      make_account_current do
        workspace_id = Account.current.workspaces.first.display_id

        task_created_event = {
          performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s },
          events: [{ name: 'task_action', value: 'create' }]
        }
        parent_problem_condition = {
          all: [{
            evaluate_on: 'problem',
            name: 'priority',
            operator: 'is',
            value: Itil::ProblemConstants::PRIORITY_KEYS_BY_TOKEN[:urgent].to_s,
            parent_value: '',
            multilevel_key: 'Problem Fields',
            multilevel_label: 'Problem Fields.Priority'
          }]
        }
        set_status_action = { target: 'task', actions: [{ name: 'status', value: '2' }] }

        wf_id = task_workflow_builder(
          workspace_id: workspace_id, name: 'parent_problem_cond_wf',
          task_parent_id: task_parent_id, headers: headers
        ).on_event(task_created_event)
         .with_condition(parent_problem_condition)
         .then_action(set_status_action)
         .publish!
        @created_workflow_ids << wf_id
      end

      create_problem(
        subject: 'Urgent problem for parent condition test',
        description: 'Problem with urgent priority to test parent condition',
        requester_id: admin_user.id,
        priority: Itil::ProblemConstants::PRIORITY_KEYS_BY_TOKEN[:urgent],
        status: 1,
        impact: 1,
        headers: api_headers
      )
      expect(response).to have_http_status(:created),
        "problem create failed: #{response.status}: #{response.body}"
      problem_json = JSON.parse(response.body)
      problem_id = problem_json.dig('problem', 'id')
      expect(problem_id).to be_present

      task_body = { title: 'Task on urgent problem', description: 'Should trigger parent condition workflow' }
      Sidekiq::Testing.inline! do
        create_problem_task(problem_id: problem_id, body: task_body, headers: api_headers)
      end
      expect(response).to have_http_status(:created),
        "task create failed: #{response.status}: #{response.body}"
      task_json = JSON.parse(response.body)
      task_id = task_json.dig('task', 'id')

      get_problem(problem_id: problem_id, headers: api_headers)
      expect(response).to have_http_status(:ok)
      problem_detail = JSON.parse(response.body)
      expect(problem_detail.dig('problem', 'priority')).to eq(Itil::ProblemConstants::PRIORITY_KEYS_BY_TOKEN[:urgent])

      get_problem_task(problem_id: problem_id, task_id: task_id, headers: api_headers)
      expect(response).to have_http_status(:ok)
      fetched_task = JSON.parse(response.body)
      expect(fetched_task.dig('task', 'status')).to eq(2),
        "Expected task status 2 (In Progress) but got #{fetched_task.dig('task', 'status')}"
    end
  end

  shared_examples 'parent change condition workflow' do
    include_context 'task automator stubs'

    it 'runs task workflow action when parent change matches condition',
       testID: %w[61633892 61633893 61633894] do
      task_parent_id = Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:change]
      workspace_id = nil

      make_account_current do
        workspace_id = Account.current.workspaces.first.display_id

        task_created_event = {
          performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s },
          events: [{ name: 'task_action', value: 'create' }]
        }
        parent_change_condition = {
          all: [{
            evaluate_on: 'change',
            name: 'priority',
            operator: 'is',
            value: Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:urgent].to_s,
            parent_value: '',
            multilevel_key: 'Change Fields',
            multilevel_label: 'Change Fields.Priority'
          }]
        }
        set_status_action = { target: 'task', actions: [{ name: 'status', value: '2' }] }

        wf_id = task_workflow_builder(
          workspace_id: workspace_id, name: 'parent_change_cond_wf',
          task_parent_id: task_parent_id, headers: headers
        ).on_event(task_created_event)
         .with_condition(parent_change_condition)
         .then_action(set_status_action)
         .publish!
        @created_workflow_ids << wf_id
      end

      create_change(
        subject: 'Urgent change for parent condition test',
        description: '<p>Change with urgent priority to test parent condition</p>',
        requester_id: admin_user.id,
        priority: Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:urgent],
        impact: 1,
        risk: 1,
        change_type: 1,
        workspace_id: workspace_id,
        planned_start_date: 1.day.from_now.iso8601,
        planned_end_date: 3.days.from_now.iso8601,
        headers: api_headers
      )
      expect(response).to have_http_status(:created),
        "change create failed: #{response.status}: #{response.body}"
      change_json = JSON.parse(response.body)
      change_id = change_json.dig('change', 'id')
      expect(change_id).to be_present

      task_body = { title: 'Task on urgent change', description: 'Should trigger parent condition workflow' }
      Sidekiq::Testing.inline! do
        create_change_task(change_id: change_id, body: task_body, headers: api_headers)
      end
      expect(response).to have_http_status(:created),
        "task create failed: #{response.status}: #{response.body}"
      task_json = JSON.parse(response.body)
      task_id = task_json.dig('task', 'id')

      get_change(change_id: change_id, headers: api_headers)
      expect(response).to have_http_status(:ok)
      change_detail = JSON.parse(response.body)
      expect(change_detail.dig('change', 'priority')).to eq(Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:urgent])

      list_change_notes(change_id: change_id, headers: api_headers)
      expect(response).to have_http_status(:ok)

      get_change_task(change_id: change_id, task_id: task_id, headers: api_headers)
      expect(response).to have_http_status(:ok)
      fetched_task = JSON.parse(response.body)
      expect(fetched_task.dig('task', 'status')).to eq(2),
        "Expected task status 2 (In Progress) but got #{fetched_task.dig('task', 'status')}"
    end
  end

  shared_examples 'parent release condition workflow' do
    include_context 'task automator stubs'

    it 'runs task workflow action when parent release matches condition',
       testID: %w[61633895 61633896 61633897] do
      task_parent_id = Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:release]

      make_account_current do
        workspace_id = Account.current.workspaces.first.display_id

        task_created_event = {
          performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s },
          events: [{ name: 'task_action', value: 'create' }]
        }
        parent_release_condition = {
          all: [{
            evaluate_on: 'release',
            name: 'priority',
            operator: 'is',
            value: Itil::ReleaseConstants::PRIORITY_KEYS_BY_TOKEN[:urgent].to_s,
            parent_value: '',
            multilevel_key: 'Release Fields',
            multilevel_label: 'Release Fields.Priority'
          }]
        }
        set_status_action = { target: 'task', actions: [{ name: 'status', value: '2' }] }

        wf_id = task_workflow_builder(
          workspace_id: workspace_id, name: 'parent_release_cond_wf',
          task_parent_id: task_parent_id, headers: headers
        ).on_event(task_created_event)
         .with_condition(parent_release_condition)
         .then_action(set_status_action)
         .publish!
        @created_workflow_ids << wf_id
      end

      create_release(
        subject: 'Urgent release for parent condition test',
        priority: Itil::ReleaseConstants::PRIORITY_KEYS_BY_TOKEN[:urgent],
        # Release v2 requires status on create in CI; change create omits status separately.
        status: 1,
        release_type: 1,
        planned_start_date: 1.day.from_now.iso8601,
        planned_end_date: 3.days.from_now.iso8601,
        headers: api_headers
      )
      expect(response).to have_http_status(:created),
        "release create failed: #{response.status}: #{response.body}"
      release_json = JSON.parse(response.body)
      release_id = release_json.dig('release', 'id')
      expect(release_id).to be_present

      task_body = { title: 'Task on urgent release', description: 'Should trigger parent condition workflow' }
      Sidekiq::Testing.inline! do
        create_release_task(release_id: release_id, body: task_body, headers: api_headers)
      end
      expect(response).to have_http_status(:created),
        "task create failed: #{response.status}: #{response.body}"
      task_json = JSON.parse(response.body)
      task_id = task_json.dig('task', 'id')

      get_release(release_id: release_id, headers: api_headers)
      expect(response).to have_http_status(:ok)
      release_detail = JSON.parse(response.body)
      expect(release_detail.dig('release', 'priority')).to eq(Itil::ReleaseConstants::PRIORITY_KEYS_BY_TOKEN[:urgent])

      list_release_notes(release_id: release_id, headers: api_headers)
      expect(response).to have_http_status(:ok)

      get_release_task(release_id: release_id, task_id: task_id, headers: api_headers)
      expect(response).to have_http_status(:ok)
      fetched_task = JSON.parse(response.body)
      expect(fetched_task.dig('task', 'status')).to eq(2),
        "Expected task status 2 (In Progress) but got #{fetched_task.dig('task', 'status')}"
    end
  end

  describe 'parent ticket condition' do
    it_behaves_like 'parent ticket condition workflow'
  end

  describe 'parent problem condition' do
    it_behaves_like 'parent problem condition workflow'
  end

  describe 'parent change condition' do
    it_behaves_like 'parent change condition workflow'
  end

  describe 'parent release condition' do
    it_behaves_like 'parent release condition workflow'
  end

  context 'when er_subflows is enabled' do
    before do
      make_account_current do
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
      end
    end

    after do
      make_account_current do
        Account.current.clear_er_wf_execution_job_id!
        Account.current.clear_er_subflows!
      end
    end

    describe 'parent ticket condition' do
      it_behaves_like 'parent ticket condition workflow'
    end

    describe 'parent problem condition' do
      it_behaves_like 'parent problem condition workflow'
    end

    describe 'parent change condition' do
      it_behaves_like 'parent change condition workflow'
    end

    describe 'parent release condition' do
      it_behaves_like 'parent release condition workflow'
    end
  end
end
