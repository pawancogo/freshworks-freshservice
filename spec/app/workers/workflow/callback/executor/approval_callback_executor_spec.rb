# frozen_string_literal: true

require 'spec_helper'
require 'securerandom'

RSpec.describe Workflow::Callback::Executor::ApprovalCallbackExecutor do
  include TicketHelper
  include WorkflowsHelper
  include UsersHelper
  include Itil::ProblemHelper
  include Itil::ChangeHelper
  include Itil::ReleaseHelper
  include Itil::ItilModuleHelper

  before { @agent.make_current }
  before_all do
    ActsAsTenant.current_tenant = @account
    @agent.make_current
    @sample_params = sample_params
  end

  def create_workflow
    workflow_hash = {
      name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
      status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' }, 40002 => { c: '3', r: '1' } },
      events: [{
        wf_node: 1,
        data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'service_request', value: 'create'}]},
        flow: { 1 => 40001, 40001 => 2 }, label: 'Service request is raised',
        nodes: [
          action_hash(40001, 'ticket', 'Send approval mail', 'send_approval_mail', Account.current.users.first.id.to_s)
        ]
      },
      {
        wf_node: 2,
        data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'approval_status', from: '--', to: '--'}]},
        flow: { 2 => { 1 => 40002 } }, label: 'Approval',
        additional_config: { visible: 0, type: 1 },
        nodes: [
          action_hash(40002, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
        ]
      }]
    }
    @workflow = create_consolidated_workflow(workflow_hash)
  end

  def sample_params
    @wf_jid = SecureRandom.hex
    @evaluate_on = create_ticket
    {
      account_id: Account.current.id,
      pod: 'poduseast1',
      region: 'us-east-1',
      entity_id: @evaluate_on.id,
      entity_type: 'Helpdesk::Ticket',
      wf_process_id: 'e18e37a7-f460-4992-9fbf-d4e739d793a4',
      exec_wf_count: 4,
      wf_jid: @wf_jid,
      wf_event_trigger_ids: [create_workflow.id],
      workflow_id: @workflow.id,
      observer_doer_id: User.current.id,
      observer_type: nil,
      can_trigger_callback: true
    }
  end

  describe '#initialize' do
    it 'should initialize with correct attributes' do
      params = @sample_params.deep_dup
      executor = Workflow::Callback::Executor::ApprovalCallbackExecutor.new(params)

      expect(executor.args).to eq(params)
      expect(executor.evaluate_on).to eq(@evaluate_on)
      expect(executor.doer).to eq(User.current)
      expect(executor.workflow).to eq(@workflow)
      expect(executor.is_global_workflow).to eq(@workflow.workspace_id.eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID))
    end

    it 'should handle exceptions during initialization' do
      params = @sample_params.deep_dup.merge(entity_id: 999999)
      expect { Workflow::Callback::Executor::ApprovalCallbackExecutor.new(params) }.to raise_error(Workflow::Exceptions::Common::RecordNotFound)
    end

    it 'should handle missing workflow' do
      params = @sample_params.deep_dup.merge(workflow_id: 999999)
      expect { Workflow::Callback::Executor::ApprovalCallbackExecutor.new(params) }.to raise_error(Workflow::Exceptions::Common::RecordNotFound)
    end

    it 'should handle missing observer_doer_id' do
      params = @sample_params.deep_dup.merge(observer_doer_id: nil)
      executor = Workflow::Callback::Executor::ApprovalCallbackExecutor.new(params)
      expect(executor.doer).to be_nil
    end

    it 'should handle invalid observer_doer_id' do
      params = @sample_params.deep_dup.merge(observer_doer_id: 999999)
      executor = Workflow::Callback::Executor::ApprovalCallbackExecutor.new(params)
      expect(executor.doer).to be_nil
    end
  end

  describe '#resume_execution' do
    it 'should execute the callback successfully' do
      executor = Workflow::Callback::Executor::ApprovalCallbackExecutor.new(@sample_params.deep_dup)
      allow(executor).to receive(:trigger_execution)
      expect { executor.resume_execution }.not_to raise_error
    end

    it 'should handle exceptions during execution' do
      executor = Workflow::Callback::Executor::ApprovalCallbackExecutor.new(@sample_params.deep_dup)
      allow(executor).to receive(:set_thread_context).and_raise(StandardError.new('Test error'))
      allow(executor).to receive(:handle_exception)

      expect { executor.resume_execution }.to raise_error(StandardError, 'Test error')
      expect(executor).to have_received(:handle_exception)
    end

    it 'should clear thread context even when exceptions occur' do
      executor = Workflow::Callback::Executor::ApprovalCallbackExecutor.new(@sample_params.deep_dup)
      allow(executor).to receive(:set_thread_context).and_raise(StandardError.new('Test error'))
      allow(executor).to receive(:handle_exception)
      allow(executor).to receive(:clear_thread_context)

      begin
        executor.resume_execution
      rescue StandardError
        # Ignore the error
      end

      expect(executor).to have_received(:clear_thread_context)
    end
  end

  describe '#execute_cascade_workflows' do
    it 'should not execute cascade workflows when evaluate_on is nil' do
      params = @sample_params.deep_dup
      executor = Workflow::Callback::Executor::ApprovalCallbackExecutor.new(params)
      allow(executor).to receive(:load_event_context).and_return({})
      allow(executor).to receive(:evaluate_on).and_return(nil)
      executor.instance_variable_set(:@evaluate_on, nil)

      expect(executor).not_to receive(:execute_untriggred_workflows)
      expect(executor).not_to receive(:construct_approval_meta)
      expect(executor).not_to receive(:save_evaluate_on)

      executor.send(:execute_cascade_workflows)
    end

    it 'should execute cascade workflows when current_wf_data is present' do
      params = @sample_params.deep_dup
      executor = Workflow::Callback::Executor::ApprovalCallbackExecutor.new(params)
      current_wf_data = { 'matched_workflows' => [1, 2, 3] }

      allow(executor).to receive(:load_event_context).and_return(current_wf_data)
      allow(executor).to receive(:evaluate_on).and_return(@evaluate_on)
      allow(executor).to receive(:resolve_workflow_id).and_return(@workflow.id)
      expect(executor).to receive(:execute_untriggred_workflows).with(current_wf_data, @evaluate_on, executor.is_global_workflow).and_return(@evaluate_on)
      expect(executor).to receive(:construct_approval_meta).with(@evaluate_on, true, 'APPROVAL_CALLBACK_EXECUTOR')
      expect(executor).to receive(:save_evaluate_on).with(@evaluate_on)

      executor.send(:execute_cascade_workflows)
    end

    it 'should handle empty current_wf_data' do
      params = @sample_params.deep_dup
      executor = Workflow::Callback::Executor::ApprovalCallbackExecutor.new(params)

      allow(executor).to receive(:load_event_context).and_return({})
      allow(executor).to receive(:evaluate_on).and_return(@evaluate_on)
      allow(executor).to receive(:resolve_workflow_id).and_return(@workflow.id)

      expect(executor).not_to receive(:execute_untriggred_workflows)
      expect(executor).to receive(:construct_approval_meta).with(@evaluate_on, true, 'APPROVAL_CALLBACK_EXECUTOR')
      expect(executor).to receive(:save_evaluate_on).with(@evaluate_on)

      executor.send(:execute_cascade_workflows)
    end
  end

  describe '#set_thread_context' do
    it 'should set the correct thread context' do
      params = @sample_params.deep_dup
      executor = Workflow::Callback::Executor::ApprovalCallbackExecutor.new(params)

      # Set Current.wf_event_trigger_ids to ensure it's not nil when logged
      expect(executor).to receive(:log_infos).with("#{params[:wf_event_trigger_ids]}", %w[APPROVAL_CALLBACK PROCESSED_WORKFLOWS])

      executor.send(:set_thread_context)
    end
  end

  describe '#clear_thread_context' do
    it 'should clear the thread context' do
      params = @sample_params.deep_dup
      executor = Workflow::Callback::Executor::ApprovalCallbackExecutor.new(params)

      allow(executor).to receive(:super)
      expect(Current).to receive(:wf_event_trigger_ids=).with(nil)

      executor.send(:clear_thread_context)
    end
  end

  describe '#cascade_enabled?' do
    it 'returns true when evaluate_on is present and next_node is nil' do
      params = @sample_params.deep_dup
      executor = Workflow::Callback::Executor::ApprovalCallbackExecutor.new(params)

      expect(executor.send(:cascade_enabled?)).to be_truthy
    end

    it 'returns true when evaluate_on is present and non_blocking_approval_enabled is true' do
      params = @sample_params.deep_dup.merge(next_node: 'some_node')
      executor = Workflow::Callback::Executor::ApprovalCallbackExecutor.new(params)
      allow(@evaluate_on).to receive(:non_blocking_approval_enabled?).and_return(true)
      allow(executor).to receive(:evaluate_on).and_return(@evaluate_on)

      expect(executor.send(:cascade_enabled?)).to be_truthy
    end

    it 'returns false when evaluate_on is present, next_node is present, and non_blocking_approval_enabled is false' do
      params = @sample_params.deep_dup.merge(next_node: 'some_node')
      executor = Workflow::Callback::Executor::ApprovalCallbackExecutor.new(params)
      allow(@evaluate_on).to receive(:non_blocking_approval_enabled?).and_return(false)

      expect(executor.send(:cascade_enabled?)).to be_falsey
    end

    it 'returns false when evaluate_on is nil' do
      params = @sample_params.deep_dup
      executor = Workflow::Callback::Executor::ApprovalCallbackExecutor.new(params)
      executor.instance_variable_set(:@evaluate_on, nil)

      expect(executor.send(:cascade_enabled?)).to be_falsey
    end
  end

  describe 'CONSTRUCT_APPROVAL_META' do
    let(:executor) { Object.new.extend(Va::Util) }
    let(:event_context) { Object.new.extend(Va::EventContext) }
    let(:workflow) { create_workflow }
    let(:callback_true_meta_keys) do
      %i[next_node workflow_id account_id pod region entity_id entity_type wf_process_id exec_wf_count wf_jid
         wf_event_trigger_ids observer_doer_id observer_type can_trigger_callback request_id]
    end
    let(:callback_false_meta_keys) do
      %i[next_node workflow_id can_trigger_callback]
    end

    context 'ticket' do
      it 'should validate contruct approval cases for ticket' do
        ticket = create_ticket
        allow(ticket).to receive(:non_blocking_approval_enabled?).and_return(true)
        ticket.workflow_approval_info = { approval_group: [] }
        ticket.approval_meta_info = { next_node: 2, workflow_id: workflow.id }
        # when callback is true
        executor.send(:construct_approval_meta, ticket, true, 'PROCESS_EXECUTION')
        expect(ticket.approval_meta_info[:can_trigger_callback]).to be_truthy
        expect(ticket.approval_meta_info.keys).to be_eql(callback_true_meta_keys)
        event_context.instance_variable_set(:@evaluate_on, ticket)
        expect(event_context.send(:approval_event)).to be_eql(workflow.id)

        # when callback is false
        ticket.workflow_approval_info = { approval_group: [] }
        ticket.approval_meta_info = { next_node: 2, workflow_id: workflow.id }
        executor.send(:construct_approval_meta, ticket, false, 'PROCESS_EXECUTION')
        expect(ticket.approval_meta_info[:can_trigger_callback]).to be_falsey
        expect(ticket.approval_meta_info.keys).to be_eql(callback_false_meta_keys)
      ensure
        ticket.destroy
      end

      it 'should override trigger callback when subflow leaf node approval' do
        ticket = create_ticket
        ticket.workflow_approval_info = { approval_group: [] }
        ticket.approval_meta_info = { next_node: nil, workflow_id: workflow.id, linear_resumption: true }
        executor.send(:construct_approval_meta, ticket, false, 'PROCESS_EXECUTION')
        expect(ticket.approval_meta_info[:can_trigger_callback]).to be_truthy
        expect(ticket.approval_meta_info.keys - [:linear_resumption]).to be_eql(callback_true_meta_keys)
      end

      it 'should get subflow_node_id if flag enabled' do
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
        ticket = create_ticket
        allow(ticket).to receive(:non_blocking_approval_enabled?).and_return(true)
        ticket.workflow_approval_info = { approval_group: [] }
        ticket.approval_meta_info = { next_node: 2, workflow_id: workflow.id }
        ticket.instance_variable_set(:@subflow_node_id, 123)
        allow(workflow).to receive(:subflow?).and_return(true)
        allow(Workflow::WfBase).to receive(:find_by).with(account_id: Account.current.id, id: workflow.id).and_return(workflow)
        executor.send(:construct_approval_meta, ticket, true, 'PROCESS_EXECUTION')
        expect(ticket.approval_meta_info[:can_trigger_callback]).to be_truthy
        expect(ticket.approval_meta_info.key?(:subflow_node_id)).to be_truthy
      ensure
        Account.current.clear_er_wf_execution_job_id!
        Account.current.clear_er_subflows!
      end

      it 'should not get subflow_node_id if flag disabled' do
        ticket = create_ticket
        allow(ticket).to receive(:non_blocking_approval_enabled?).and_return(true)
        ticket.workflow_approval_info = { approval_group: [] }
        ticket.approval_meta_info = { next_node: 2, workflow_id: workflow.id }
        executor.send(:construct_approval_meta, ticket, true, 'PROCESS_EXECUTION')
        expect(ticket.approval_meta_info[:can_trigger_callback]).to be_truthy
        expect(ticket.approval_meta_info.key?(:subflow_node_id)).to be_falsey
      end

      it 'should contruct approval meta when non-blocking disabled and approval as leaf node' do
        ticket = create_ticket
        allow(ticket).to receive(:non_blocking_approval_enabled?).and_return(false)
        ticket.workflow_approval_info = { approval_group: [] }
        ticket.approval_meta_info = { next_node: nil, workflow_id: workflow.id }
        # when callback is true
        executor.send(:construct_approval_meta, ticket, true, 'PROCESS_EXECUTION')
        expect(ticket.approval_meta_info[:can_trigger_callback]).to be_truthy
        expect(ticket.approval_meta_info.keys).to be_eql(callback_true_meta_keys)
      ensure
        ticket.destroy
      end

      it 'should not construct approval meta when workflow_approval_info is nil' do
        ticket = create_ticket
        ticket.workflow_approval_info = nil
        ticket.approval_meta_info = { next_node: 2, workflow_id: workflow.id }

        result = executor.send(:construct_approval_meta, ticket, true, 'PROCESS_EXECUTION')
        expect(result).to be_nil
      ensure
        ticket.destroy
      end
    end

    context 'Change' do
      it 'should contruct approval for ticket when non-blocking enabled' do
        change = create_change
        allow(change).to receive(:non_blocking_approval_enabled?).and_return(true)
        change.workflow_approval_info = { approval_group: [] }
        change.approval_meta_info = { next_node: 2, workflow_id: workflow.id }
        # when callback is true
        executor.send(:construct_approval_meta, change, true, 'PROCESS_EXECUTION')
        expect(change.approval_meta_info[:can_trigger_callback]).to be_truthy
        expect(change.approval_meta_info.keys).to be_eql(callback_true_meta_keys)
        event_context.instance_variable_set(:@evaluate_on, change)
        expect(event_context.send(:approval_event)).to be_eql(workflow.id)

        # when callback is false
        change.workflow_approval_info = { approval_group: [] }
        change.approval_meta_info = { next_node: 2, workflow_id: workflow.id }
        executor.send(:construct_approval_meta, change, false, 'PROCESS_EXECUTION')
        expect(change.approval_meta_info[:can_trigger_callback]).to be_falsey
        expect(change.approval_meta_info.keys).to be_eql(callback_false_meta_keys)
      ensure
        change.destroy
      end
    end

    context 'Problem and Release' do
      it 'should not process if evaluate on is either problem or release' do
        problem = create_problem
        res = executor.send(:construct_approval_meta, problem, true, 'PROCESS_EXECUTION')
        expect(res).to be_nil
        event_context.instance_variable_set(:@evaluate_on, problem)
        expect(event_context.send(:approval_event)).to be_falsey

        release = create_release
        res = executor.send(:construct_approval_meta, release, true, 'PROCESS_EXECUTION')
        expect(res).to be_nil
      ensure
        release.destroy
        problem.destroy
      end
    end

    context 'IT Task' do
      it 'should construct approval meta for IT Task with ticket as taskable' do
        ticket = create_ticket
        it_task = create_task(user_id: @agent.id,
                          taskable_id: ticket.id,
                          taskable_type: ticket.class.name,
                          title: Faker::Lorem.sentence,
                          description: Faker::Lorem.paragraph,
                          status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
                          owner_id: @agent.id)
        allow(it_task.taskable).to receive(:non_blocking_approval_enabled?).and_return(true)
        it_task.taskable.workflow_approval_info = { approval_group: [] }
        it_task.taskable.approval_meta_info = { next_node: 2, workflow_id: workflow.id }
        executor.send(:construct_approval_meta, it_task, true, 'PROCESS_EXECUTION')
        expect(it_task.taskable.approval_meta_info[:can_trigger_callback]).to be_truthy
        expect(it_task.taskable.approval_meta_info.keys).to be_eql(callback_true_meta_keys)
        event_context.instance_variable_set(:@evaluate_on, it_task)
        expect(event_context.send(:approval_event)).to be_eql(workflow.id)
      ensure
        ticket.destroy
        it_task.destroy
      end

      it 'should construct approval meta for IT Task with change as taskable' do
        change = create_change
        it_task = create_task(user_id: @agent.id,
                          taskable_id: change.id,
                          taskable_type: change.class.name,
                          title: Faker::Lorem.sentence,
                          description: Faker::Lorem.paragraph,
                          status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
                          owner_id: @agent.id)
        allow(it_task.taskable).to receive(:non_blocking_approval_enabled?).and_return(true)
        it_task.taskable.workflow_approval_info = { approval_group: [] }
        it_task.taskable.approval_meta_info = { next_node: 2, workflow_id: workflow.id }
        executor.send(:construct_approval_meta, it_task, true, 'PROCESS_EXECUTION')
        expect(it_task.taskable.approval_meta_info[:can_trigger_callback]).to be_truthy
        expect(it_task.taskable.approval_meta_info.keys).to be_eql(callback_true_meta_keys)
        event_context.instance_variable_set(:@evaluate_on, it_task)
        expect(event_context.send(:approval_event)).to be_eql(workflow.id)
      ensure
        change.destroy
        it_task.destroy
      end

      it 'should not process if IT Task has problem as taskable' do
        problem = create_problem
        it_task = create_task(user_id: @agent.id,
                          taskable_id: problem.id,
                          taskable_type: problem.class.name,
                          title: Faker::Lorem.sentence,
                          description: Faker::Lorem.paragraph,
                          status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
                          owner_id: @agent.id)

        res = executor.send(:construct_approval_meta, it_task, true, 'PROCESS_EXECUTION')
        expect(res).to be_nil
        event_context.instance_variable_set(:@evaluate_on, it_task)
        expect(event_context.send(:approval_event)).to be_falsey
      ensure
        problem.destroy
        it_task.destroy
      end
    end
  end

  describe 'Execution worker methods' do
    let(:executor) { Object.new.extend(Workflow::ExecutionWorkerMethods) }
    let(:evaluate_on) { create_ticket }
    let(:workflow) { create_workflow }

    it 'should not execute next workflow if the resumption is from approval node' do
      Account.current.enable_wf_seamless_exe!
      allow(Rails.logger).to receive(:info).and_call_original
      Thread.current[:approval_node_resumption] = true
      Thread.current[:observer_doer_id] = evaluate_on.requester.id
      executor.send(:post_callback_execution, evaluate_on, nil, true, workflow)
      expect(Rails.logger).to have_received(:info).with(a_string_including('Leaf node of Timer / Approval resumption flow attained')).at_least(:once)
    ensure
      Account.current.clear_wf_seamless_exe!
      Thread.current[:approval_node_resumption] = nil
      Thread.current[:observer_doer_id] = nil
    end

    it 'should not execute next workflow if the resumption is from approval node' do
      Account.current.enable_wf_seamless_exe!
      Thread.current[:approval_node_resumption] = true
      allow(evaluate_on).to receive(:blocked?).and_return(false)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:pass_through).and_return(evaluate_on)
      res = executor.send(:post_callback_execution, evaluate_on, workflow.events.last, true, workflow)
      expect(res).to be_nil
    ensure
      Account.current.clear_wf_seamless_exe!
      Thread.current[:approval_node_resumption] = nil
    end
  end

  describe 'save_meta_infos method' do
    let(:executor) { Object.new.extend(Workflow::ExecutionWorkerMethods) }
    let(:workflow) { create_workflow }

    context 'with Helpdesk::Ticket' do
      let(:ticket) { create_ticket }

      it 'should construct approval meta for ticket' do
        expect(executor).to receive(:construct_approval_meta).with(ticket, true, 'EXECUTION_WORKER_METHODS')
        executor.send(:save_meta_infos, ticket, workflow)
      end

      it 'should not construct approval meta when trigger_callback is false' do
        Thread.current[:approval_node_resumption] = true
        expect(executor).to receive(:construct_approval_meta).with(ticket, false, 'EXECUTION_WORKER_METHODS')
        executor.send(:save_meta_infos, ticket, workflow)
      ensure
        Thread.current[:approval_node_resumption] = nil
      end
    end

    context 'with Itil::Change' do
      let(:change) { create_change }

      it 'should construct approval meta for change' do
        expect(executor).to receive(:construct_approval_meta).with(change, true, 'EXECUTION_WORKER_METHODS')
        executor.send(:save_meta_infos, change, workflow)
      end

      it 'should not construct approval meta when timer_node_resumption is true' do
        Thread.current[:timer_node_resumption] = true
        expect(executor).to receive(:construct_approval_meta).with(change, false, 'EXECUTION_WORKER_METHODS')
        executor.send(:save_meta_infos, change, workflow)
      ensure
        Thread.current[:timer_node_resumption] = nil
      end
    end

    context 'with Itil::ItTask with different taskable types' do
      context 'with ticket as taskable' do
        let(:ticket) { create_ticket }
        let(:it_task) do
          create_task(
            user_id: @agent.id,
            taskable_id: ticket.id,
            taskable_type: ticket.class.name,
            title: Faker::Lorem.sentence,
            description: Faker::Lorem.paragraph,
            status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
            owner_id: @agent.id
          )
        end

        it 'should construct approval meta for it_task with ticket taskable' do
          expect(executor).to receive(:construct_approval_meta).with(it_task, true, 'EXECUTION_WORKER_METHODS')
          executor.send(:save_meta_infos, it_task, workflow)
        end
      end

      context 'with change as taskable' do
        let(:change) { create_change }
        let(:it_task) do
          create_task(
            user_id: @agent.id,
            taskable_id: change.id,
            taskable_type: change.class.name,
            title: Faker::Lorem.sentence,
            description: Faker::Lorem.paragraph,
            status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
            owner_id: @agent.id
          )
        end

        it 'should construct approval meta for it_task with change taskable' do
          expect(executor).to receive(:construct_approval_meta).with(it_task, true, 'EXECUTION_WORKER_METHODS')
          executor.send(:save_meta_infos, it_task, workflow)
        end
      end

      context 'with problem as taskable' do
        let(:problem) { create_problem }
        let(:it_task) do
          create_task(
            user_id: @agent.id,
            taskable_id: problem.id,
            taskable_type: problem.class.name,
            title: Faker::Lorem.sentence,
            description: Faker::Lorem.paragraph,
            status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
            owner_id: @agent.id
          )
        end

        it 'should not construct approval meta for it_task with problem taskable' do
          expect(executor).not_to receive(:construct_approval_meta)
          executor.send(:save_meta_infos, it_task, workflow)
        end
      end

      context 'with unsupported taskable type' do
        let(:unsupported_taskable) { double('UnsupportedTaskable', class: Object) }
        let(:it_task) { double('ItTask', is_a?: true, taskable: unsupported_taskable) }

        it 'should not construct approval meta for it_task with unsupported taskable' do
          expect(executor).not_to receive(:construct_approval_meta)
          executor.send(:save_meta_infos, it_task, workflow)
        end
      end
    end

    context 'with unsupported entity type' do
      let(:unsupported_entity) { double('UnsupportedEntity', is_a?: false, class: Object) }

      it 'should not construct approval meta for unsupported entity' do
        expect(executor).not_to receive(:construct_approval_meta)
        executor.send(:save_meta_infos, unsupported_entity, workflow)
      end
    end
  end

  describe 'helper methods' do
    let(:executor) { Workflow::Callback::Executor::ApprovalCallbackExecutor.new(@sample_params.deep_dup) }

    it 'returns correct node_type' do
      expect(executor.send(:node_type)).to eq(:approval)
    end

    it 'returns correct wf_trigger_event' do
      # Store the wf_event_trigger_ids in Current before testing
      Current.wf_event_trigger_ids = executor.args[:wf_event_trigger_ids]
      expect(executor.send(:wf_trigger_event)).to eq(executor.args[:wf_event_trigger_ids])
    end

    it 'returns false for can_log_workflow_execution?' do
      expect(executor.send(:can_log_workflow_execution?)).to be_falsey
    end

    it 'delegates can_trigger_workflows? to cascade_enabled?' do
      expect(executor).to receive(:cascade_enabled?).and_return(true)
      expect(executor.send(:can_trigger_workflows?)).to be_truthy
    end

    it 'returns false for persist_context_on_resume?' do
      expect(executor.send(:persist_context_on_resume?)).to be_falsey
    end
  end

  it 'should validate approval callback worker' do
    file_key = 'test_file_key'
    params_json = @sample_params.to_json
    allow(CloudAdapter::Storage).to receive(:read).with(file_key, S3_CONFIG[:bucket]).and_return(params_json)

    # Expect the logger to receive info with the data params
    allow(Rails.logger).to receive(:info)
    expect(Rails.logger).to receive(:info).with(/\[APPROVAL_CALLBACK\]\[DATA_PARAMS\]/).at_least(:once)

    allow_any_instance_of(Workflow::Callback::Executor::ApprovalCallbackExecutor).to receive(:resume_execution)
    Workflow::ApprovalCallbackWorker.new.perform(file_key: file_key)
  end
end
