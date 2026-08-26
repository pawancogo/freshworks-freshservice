# frozen_string_literal: true

RSpec.describe 'Admin Change Automators', type: :request do
  include Integration::Core::ChangesApiHelper
  include Integration::Automator::ChangeAutomatorApiHelper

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
      Account.current.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['change']).destroy_all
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

    it 'creates a change automator on sla_violated, publishes it, and verifies it runs when change SLA is violated', testID: %w[61796738] do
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
        set_priority_action = { target: 'change', actions: [{ name: 'priority', value: '3' }] }
        change_workflow_builder(workspace_id: workspace_id, name: 'sla_violated_wf', headers: headers)
          .on_event(sla_violated_event)
          .then_action(set_priority_action)
          .publish!

        Sidekiq::Testing.inline! do
          create_change(
            subject: 'SLA violator change',
            description: 'Change that will violate SLA',
            requester_id: admin_user.id,
            headers: api_headers,
            priority: 2,
            status: 1,
            change_type: 1,
            impact: 1,
            risk: 1,
            workspace_id: workspace_id,
            planned_start_date: (Time.zone.now + 1.day).utc.iso8601,
            planned_end_date: (Time.zone.now + 2.days).utc.iso8601
          )
        end
      end

      expect(response).to have_http_status(:created),
        "change create failed with #{response.status}: #{response.body}"
      change_json = JSON.parse(response.body)
      change_id = change_json.dig('change', 'id')
      expect(change_id).to be_present

      # API returns display_id as "id"; find change by display_id
      change = Itil::Change.find_by(account_id: admin_user.account_id, display_id: change_id)
      expect(change).to be_present, "Change with display_id #{change_id} not found"
      change.update_columns(due_by: 1.hour.ago)

      make_account_current do
        Sidekiq::Testing.inline! do
          change.reload
          change.set_sla_violation_flag(manual_workflow_trigger: true, sneaky_save: true)
        end
      end

      get_change(change_id: change_id, headers: api_headers)
      expect(response).to have_http_status(:ok)
      fetched_change = JSON.parse(response.body)
      expect(fetched_change.dig('change', 'priority')).to eq(3)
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

      it 'creates a change automator on sla_violated, publishes it, and verifies it runs when change SLA is violated (via WorkflowExecutor)', testID: %w[61796738] do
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
          set_priority_action = { target: 'change', actions: [{ name: 'priority', value: '3' }] }
          change_workflow_builder(workspace_id: workspace_id, name: 'sla_violated_wf', headers: headers)
            .on_event(sla_violated_event)
            .then_action(set_priority_action)
            .publish!

          Sidekiq::Testing.inline! do
            create_change(
              subject: 'SLA violator change',
              description: 'Change that will violate SLA',
              requester_id: admin_user.id,
              headers: api_headers,
              priority: 2,
              status: 1,
              change_type: 1,
              impact: 1,
              risk: 1,
              workspace_id: workspace_id,
              planned_start_date: (Time.zone.now + 1.day).utc.iso8601,
              planned_end_date: (Time.zone.now + 2.days).utc.iso8601
            )
          end
        end

        expect(response).to have_http_status(:created),
          "change create failed with #{response.status}: #{response.body}"
        change_json = JSON.parse(response.body)
        change_id = change_json.dig('change', 'id')
        expect(change_id).to be_present

        change = Itil::Change.find_by(account_id: admin_user.account_id, display_id: change_id)
        expect(change).to be_present, "Change with display_id #{change_id} not found"
        change.update_columns(due_by: 1.hour.ago)

        make_account_current do
          Sidekiq::Testing.inline! do
            change.reload
            change.set_sla_violation_flag(manual_workflow_trigger: true, sneaky_save: true)
          end
        end

        get_change(change_id: change_id, headers: api_headers)
        expect(response).to have_http_status(:ok)
        fetched_change = JSON.parse(response.body)
        expect(fetched_change.dig('change', 'priority')).to eq(3)
      end
    end
  end
end
