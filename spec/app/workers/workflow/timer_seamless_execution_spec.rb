# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Timer Node Seamless Execution', type: :worker do
  include TicketHelper
  include WorkflowsHelper
  include AgentHelper
  include WorkspaceHelper
  include UsersHelper
  include TimerSpecHelper
  setup :activate_authlogic

  before_all do
    @account ||= create_test_account
    @account.make_current
    ActsAsTenant.current_tenant = @account
    @workspace = Workspace.primary_workspace
    @workspace.make_current

    @user = add_new_user(@account, name: 'Mark')
    @agent = User.find_by(email: 'sample@freshservice.com')
    @performer = @account.system_user_from_cache
    @user.make_current
    S3Helper.enable_s3_stubs
  end

  before(:each) do
    allow(Account).to receive(:current).and_return(@account)
    allow(@account).to receive(:er_subflows?).and_return(true)
    allow(@account).to receive(:er_wf_execution_job_id?).and_return(true)
    allow(@account).to receive(:wf_seamless_exe?).and_return(true)
    allow(@account).to receive(:workflow_feature_enabled?).and_return(true)
    allow(NewRelic::Agent).to receive(:notice_error)

    setup_timer_mocks
    setup_timer_context
    clear_timer_limits
  end

  after(:each) do
    cleanup_timer_context
    clear_timer_limits
    RequestStore.clear!
    Thread.current[:scenario_action_log] = nil
  end

  describe 'Timer Node with Hidden Event and Callback Resumption' do

    context 'POSITIVE: Calendar Hours Timer with Seconds' do
      it 'schedules timer, pauses workflow, and resumes after delay' do
        workflow = Workflow::WfBase.find_by(name: '[TEST] Test Timer workflows')
        workflow.update!(status: Workflow::STATES[:active])
        timer_node = workflow.nodes.find_by(wf_node: 80001)
        hidden_event = workflow.events.find_by(wf_node: 2)

        mock_kairos_success
        ticket = Sidekiq::Testing.inline! do
          create_ticket(
            priority: 1,
            subject: 'Timer Test - Seconds',
            description: 'Testing timer with seconds'
          )
        end
        ticket.reload

        expect(ticket).to be_persisted
        expect(ticket.priority).to eq(1)

        Sidekiq::Testing.inline! do
          simulate_timer_callback(workflow, ticket, hidden_event, timer_node)
        end

        ticket.reload
        expect(ticket.priority).to eq(3)
      end
    end

    context 'POSITIVE: Multi Workflow with timers' do
      it 'schedules timer and execute second workflow and resumes 1st workflow' do
        workflow1 = Workflow::WfBase.find_by(name: '[TEST] Test Timer workflows')
        workflow2 = Workflow::WfBase.find_by(name: '[TEST] Set medium priority')
        workflow1.update!(status: Workflow::STATES[:active])
        workflow2.update!(status: Workflow::STATES[:active])
        timer_node = workflow1.nodes.find_by(wf_node: 80001)
        hidden_event = workflow1.events.find_by(wf_node: 2)

        mock_kairos_success
        ticket = Sidekiq::Testing.inline! do
          create_ticket(
            priority: 1,
            subject: 'Timer Test - Seconds',
            description: 'Testing timer with seconds'
          )
        end
        ticket.reload

        expect(ticket).to be_persisted
        expect(ticket.priority).to eq(2)

        Sidekiq::Testing.inline! do
          simulate_timer_callback(workflow1, ticket, hidden_event, timer_node)
        end

        ticket.reload
        expect(ticket.priority).to eq(3)
      end
    end

    context 'POSITIVE: Business Hours Timer' do
      it 'schedules timer with business hours calculation' do
        workflow = Workflow::WfBase.find_by(name: '[TEST] Test Timer workflows - Business Calendar')
        workflow.update!(status: Workflow::STATES[:active])
        timer_node = workflow.nodes.find_by(wf_node: 80001)
        hidden_event = workflow.events.find_by(wf_node: 2)
        mock_kairos_success
        ticket = Sidekiq::Testing.inline! do
          create_ticket(
            priority: 1,
            subject: 'Timer Test - Business Hours'
          )
        end
        ticket.reload
        expect(ticket).to be_persisted
        expect(ticket.priority).to eq(1)

        Sidekiq::Testing.inline! do
          simulate_timer_callback(workflow, ticket, hidden_event, timer_node)
        end
        ticket.reload
        expect(ticket.priority).to eq(3)
      end
    end

    context 'NEGATIVE: Workflow Deleted Before Callback' do
      it 'handles missing workflow gracefully during callback' do
        workflow = Workflow::WfBase.find_by(name: '[TEST] Test Timer workflows')
        workflow.update!(status: Workflow::STATES[:active])
        timer_node = workflow.nodes.find_by(wf_node: 80001)
        hidden_event = workflow.events.find_by(wf_node: 2)
        mock_kairos_success
        ticket = Sidekiq::Testing.inline! do
          create_ticket(
            priority: 1,
            subject: 'Timer Test - Deleted Workflow'
          )
        end
        workflow.destroy

        Sidekiq::Testing.inline! do
          simulate_timer_callback(workflow, ticket, hidden_event, timer_node)
        end
        ticket.reload
        expect(NewRelic::Agent).to have_received(:notice_error).with(
          instance_of(Workflow::Exceptions::ScheduledWorkflow::StaleError))
        expect(ticket.priority).to eq(1)  # Priority unchanged
      end
    end

    context 'NEGATIVE: Global Timer Limit Exceeded' do
      it 'fails when timer limit is reached' do
        workflow = Workflow::WfBase.find_by(name: '[TEST] Test Timer workflows')
        workflow.update!(status: Workflow::STATES[:active])

        mock_kairos_success
        set_timer_limit(10001)

        ticket = Sidekiq::Testing.inline! do
          create_ticket(
            priority: 1,
            subject: 'Timer Test - Global Limit'
          )
        end
        ticket.reload
        expect(ticket).to be_persisted
        expect(ticket.priority).to eq(1)
      end
    end

    context 'NEGATIVE: Kairos Enqueue Failure' do
      it 'handles Kairos failure gracefully' do
        workflow = Workflow::WfBase.find_by(name: '[TEST] Test Timer workflows')
        workflow.update!(status: Workflow::STATES[:active])

        mock_kairos_failure

        ticket = Sidekiq::Testing.inline! do
          create_ticket(
            priority: 1,
            subject: 'Timer Test - Kairos Failure'
          )
        end
        ticket.reload
        expect(NewRelic::Agent).to have_received(:notice_error).with(instance_of(Workflow::Exceptions::Timer::UnexpectedError)).exactly(2).times
        expect(ticket.priority).to eq(1)
      end
    end
  end
end
