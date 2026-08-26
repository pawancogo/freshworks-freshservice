# frozen_string_literal: true

RSpec.describe 'Admin Task Automators', type: :request do
  include Integration::Core::TicketApiHelper
  include Integration::Automator::TaskAutomatorApiHelper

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
      Account.current.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ittask']).destroy_all
    end
  end

  # Minimal task field double so workflow execution never calls .choices on nil when task form
  # fields are stubbed to [] (task_statuses_from_cache calls task_fields_from_cache(...).detect
  # { |fld| fld.name == 'status' && !fld.custom }.choices and expects .choices to be indexable by id).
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

  describe 'system_event ola_violated' do
    before do
      Account.current.enable_er_system_events!
      # Avoid Formserv/fixture file load when task form fields are accessed during task create API
      allow_any_instance_of(Itil::ItTaskForm).to receive(:fields).and_return([])
      # Ensure workflow pass_through/action path never sees nil when calling .choices (e.g.
      # task_statuses_from_cache uses task_fields_from_cache; stub both symbol and string :ticket).
      allow_any_instance_of(Account).to receive(:task_fields_from_cache).with(:ticket).and_return([task_status_field_double])
      allow_any_instance_of(Account).to receive(:task_fields_from_cache).with('ticket').and_return([task_status_field_double])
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

    it 'creates a task automator on ola_violated, publishes it, and verifies it runs when task OLA is violated', testID: %w[61797501] do
      api_headers = {
        'Authorization' => generate_authorization_header(admin_user),
        'Content-Type' => 'application/json'
      }
      task_parent_id = Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:ticket]

      make_account_current do
        workspace_id = Account.current.workspaces.first.display_id

        ola_violated_event = {
          performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:system_event].to_s },
          events: [{ name: 'ola_violated', value: 'ola_violated' }]
        }
        set_status_action = { target: 'task', actions: [{ name: 'status', value: '2' }] }
        task_workflow_builder(workspace_id: workspace_id, name: 'ola_violated_wf', task_parent_id: task_parent_id, headers: headers)
          .on_event(ola_violated_event)
          .then_action(set_status_action)
          .publish!

        Sidekiq::Testing.inline! do
          create_ticket(
            subject: 'Ticket with task for OLA test',
            description: 'Ticket to attach a task that will violate OLA',
            email: admin_user.email,
            priority: 1,
            status: 2,
            headers: api_headers
          )
        end
      end

      expect(response).to have_http_status(:created),
        "ticket create failed with #{response.status}: #{response.body}"
      ticket_json = JSON.parse(response.body)
      ticket_id = ticket_json.dig('ticket', 'id')
      expect(ticket_id).to be_present

      ticket = Helpdesk::Ticket.find_by(account_id: admin_user.account_id, display_id: ticket_id)
      expect(ticket).to be_present, "Ticket with display_id #{ticket_id} not found"
      task = nil
      make_account_current do
        task = FactoryBot.build(:itil_task,
          taskable_id: ticket.id,
          taskable_type: 'Helpdesk::Ticket',
          account_id: admin_user.account_id,
          user_id: admin_user.id,
          title: 'OLA violator task',
          description: 'Task that will violate OLA',
          status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
          due_date: 1.day.from_now,
          workspace_id: ticket.workspace_id)
        task.taskable_display_id = ticket.display_id
        task.set_ola_policy(true)
        task.save!(validate: false)
      end
      task_id = task.display_id

      task = Itil::ItTask.find_by(account_id: admin_user.account_id, display_id: task_id)
      expect(task).to be_present, "Task with display_id #{task_id} not found"
      task.update_columns(due_date: 1.hour.ago, updated_at: 1.hour.ago)
      task.task_state&.update_columns(ola_violated: false)

      make_account_current do
        Sidekiq::Testing.inline! do
          task.reload
          task.set_ola_violation_flag(manual_workflow_trigger: true, sneaky_save: true)
        end
      end

      get_ticket_task(ticket_id: ticket_id, task_id: task_id, headers: api_headers)
      expect(response).to have_http_status(:ok)
      fetched_task = JSON.parse(response.body)
      expect(fetched_task.dig('task', 'status')).to eq(2)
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

      it 'creates a task automator on ola_violated, publishes it, and verifies it runs when task OLA is violated (via WorkflowExecutor)', testID: %w[61797499 61797498] do
        api_headers = {
          'Authorization' => generate_authorization_header(admin_user),
          'Content-Type' => 'application/json'
        }
        task_parent_id = Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:ticket]

        make_account_current do
          workspace_id = Account.current.workspaces.first.display_id

          ola_violated_event = {
            performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:system_event].to_s },
            events: [{ name: 'ola_violated', value: 'ola_violated' }]
          }
          set_status_action = { target: 'task', actions: [{ name: 'status', value: '2' }] }
          task_workflow_builder(workspace_id: workspace_id, name: 'ola_violated_wf', task_parent_id: task_parent_id, headers: headers)
            .on_event(ola_violated_event)
            .then_action(set_status_action)
            .publish!

          Sidekiq::Testing.inline! do
            create_ticket(
              subject: 'Ticket with task for OLA test',
              description: 'Ticket to attach a task that will violate OLA',
              email: admin_user.email,
              priority: 1,
              status: 2,
              headers: api_headers
            )
          end
        end

        expect(response).to have_http_status(:created),
          "ticket create failed with #{response.status}: #{response.body}"
        ticket_json = JSON.parse(response.body)
        ticket_id = ticket_json.dig('ticket', 'id')
        expect(ticket_id).to be_present

        ticket = Helpdesk::Ticket.find_by(account_id: admin_user.account_id, display_id: ticket_id)
        expect(ticket).to be_present, "Ticket with display_id #{ticket_id} not found"
        task = nil
        make_account_current do
          task = FactoryBot.build(:itil_task,
            taskable_id: ticket.id,
            taskable_type: 'Helpdesk::Ticket',
            account_id: admin_user.account_id,
            user_id: admin_user.id,
            title: 'OLA violator task',
            description: 'Task that will violate OLA',
            status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
            due_date: 1.day.from_now,
            workspace_id: ticket.workspace_id)
          task.taskable_display_id = ticket.display_id
          task.set_ola_policy(true)
          task.save!(validate: false)
        end
        task_id = task.display_id

        task = Itil::ItTask.find_by(account_id: admin_user.account_id, display_id: task_id)
        expect(task).to be_present, "Task with display_id #{task_id} not found"
        task.update_columns(due_date: 1.hour.ago, updated_at: 1.hour.ago)
        task.task_state&.update_columns(ola_violated: false)

        make_account_current do
          Sidekiq::Testing.inline! do
            task.reload
            task.set_ola_violation_flag(manual_workflow_trigger: true, sneaky_save: true)
          end
        end

        get_ticket_task(ticket_id: ticket_id, task_id: task_id, headers: api_headers)
        expect(response).to have_http_status(:ok)
        fetched_task = JSON.parse(response.body)
        expect(fetched_task.dig('task', 'status')).to eq(2)
      end
    end
  end
end
