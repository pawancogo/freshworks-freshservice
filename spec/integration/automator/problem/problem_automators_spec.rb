# frozen_string_literal: true

RSpec.describe 'Admin Problem Automators', type: :request do
  include Integration::Core::ProblemApiHelper
  include Integration::Automator::ProblemAutomatorApiHelper

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }

  before do
    make_account_current do
      enable_feature(:workflow)
    end
    headers['HTTP_COOKIE'] = generate_cookie(admin_user)
    headers['Content-Type'] = 'application/x-www-form-urlencoded'
  end

  after do
    make_account_current do
      disable_feature(:workflow)
    end
  end

  after(:all) do
    make_account_current do
      Account.current.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['problem']).destroy_all
    end
  end

  describe 'system_event sla_violated' do
    before do
      Account.current.enable_er_system_events!
      # Sidekiq inline runs jobs after middleware clears tenant; ensure ProcessExecution runs with account set.
      # Worker uses ActsAsTenant.current_tenant (not only Account.current), so set both.
      # Normalize args so worker can read user_id (and other keys) regardless of string/symbol keys from Sidekiq.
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

    it 'creates a problem automator on sla_violated, publishes it, and verifies it runs when problem SLA is violated', testID: %w[61805507] do
      api_headers = {
        'Authorization' => generate_authorization_header(admin_user),
        'Content-Type' => 'application/json'
      }

      make_account_current do
        workspace_id = Account.current.workspaces.first.display_id

        sla_violated_event = {
          performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:system_event].to_s },
          events: [{ name: 'sla_violated', value: 'sla_violated' }]
        }
        set_priority_action = { target: 'problem', actions: [{ name: 'priority', value: '3' }] }
        problem_workflow_builder(workspace_id: workspace_id, name: 'sla_violated_wf', headers: headers)
          .on_event(sla_violated_event)
          .then_action(set_priority_action)
          .publish!

        Sidekiq::Testing.inline! do
          create_problem(
            subject: 'SLA violator problem',
            description: 'Problem that will violate SLA',
            requester_id: admin_user.id,
            headers: api_headers,
            priority: 2,
            status: 1,
            impact: 1
          )
        end
      end

      expect(response).to have_http_status(:created),
        "problem create failed with #{response.status}: #{response.body}"
      problem_json = JSON.parse(response.body)
      problem_id = problem_json.dig('problem', 'id')
      expect(problem_id).to be_present

      # API returns display_id as "id"; find problem by display_id
      problem = Itil::Problem.find_by(account_id: admin_user.account_id, display_id: problem_id)
      expect(problem).to be_present, "Problem with display_id #{problem_id} not found"
      # Backdate created_at so due_by can be in the past (for SLA violation) but still > created_at (validation)
      problem.update_columns(created_at: 3.hours.ago, updated_at: 3.hours.ago)
      problem.update_columns(due_by: 1.hour.ago)

      make_account_current do
        Sidekiq::Testing.inline! do
          problem.reload
          problem.set_sla_violation_flag(manual_workflow_trigger: true, sneaky_save: true)
        end
      end

      get_problem(problem_id: problem_id, headers: api_headers)
      expect(response).to have_http_status(:ok)
      fetched_problem = JSON.parse(response.body)
      expect(fetched_problem.dig('problem', 'priority')).to eq(3)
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

      it 'creates a problem automator on sla_violated, publishes it, and verifies it runs when problem SLA is violated (via WorkflowExecutor)', testID: %w[61805507] do
        api_headers = {
          'Authorization' => generate_authorization_header(admin_user),
          'Content-Type' => 'application/json'
        }

        make_account_current do
          workspace_id = Account.current.workspaces.first.display_id

          sla_violated_event = {
            performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:system_event].to_s },
            events: [{ name: 'sla_violated', value: 'sla_violated' }]
          }
          set_priority_action = { target: 'problem', actions: [{ name: 'priority', value: '3' }] }
          problem_workflow_builder(workspace_id: workspace_id, name: 'sla_violated_wf', headers: headers)
            .on_event(sla_violated_event)
            .then_action(set_priority_action)
            .publish!

          Sidekiq::Testing.inline! do
            create_problem(
              subject: 'SLA violator problem',
              description: 'Problem that will violate SLA',
              requester_id: admin_user.id,
              headers: api_headers,
              priority: 2,
              status: 1,
              impact: 1
            )
          end
        end

        expect(response).to have_http_status(:created),
          "problem create failed with #{response.status}: #{response.body}"
        problem_json = JSON.parse(response.body)
        problem_id = problem_json.dig('problem', 'id')
        expect(problem_id).to be_present

        problem = Itil::Problem.find_by(account_id: admin_user.account_id, display_id: problem_id)
        expect(problem).to be_present, "Problem with display_id #{problem_id} not found"
        problem.update_columns(created_at: 3.hours.ago, updated_at: 3.hours.ago)
        problem.update_columns(due_by: 1.hour.ago)

        make_account_current do
          Sidekiq::Testing.inline! do
            problem.reload
            problem.set_sla_violation_flag(manual_workflow_trigger: true, sneaky_save: true)
          end
        end

        get_problem(problem_id: problem_id, headers: api_headers)
        expect(response).to have_http_status(:ok)
        fetched_problem = JSON.parse(response.body)
        expect(fetched_problem.dig('problem', 'priority')).to eq(3)
      end
    end
  end
end
