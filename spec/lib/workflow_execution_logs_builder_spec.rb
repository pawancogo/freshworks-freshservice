# frozen_string_literal: true
require 'spec_helper'

RSpec.describe WorkflowExecutionLogsBuilder do
  include WorkflowsHelper
  include TicketHelper

  let(:builder) { described_class.new }
  let(:mock_fs_logger) { class_double('FsLogger').as_stubbed_const }
  let(:account) { @account }
  let(:wf_node) { 20001 }
  let(:event_id) { 123 }
  let(:process_id) { SecureRandom.uuid }

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    @account.features.workflow.create
    @workflow = create_workflow({ account_id: 1, module_id: 4, additional_config: { 1 => { c: '1', r: '1' }, 55003 => { c: '2', r: '1' } }, 40001 => { c: '3', r: '1' } })
    @ticket = create_ticket({ subject: Faker::Lorem.sentence,
                              description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>" })
  end

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(Current).to receive(:wf_jid).and_return(process_id)
    allow(mock_fs_logger).to receive(:workflow_exec)

    # Setup thread context
    Thread.current[:wf_jid] = 'jid_123'
    Thread.current[:ev_jid] = 'ev_jid_123'
    Thread.current[:wf_path] = +''  # Initialize as unfrozen string
  end

  after do
    # Clean up thread context
    Thread.current[:wf_jid] = nil
    Thread.current[:ev_jid] = nil
    Thread.current[:wf_path] = nil
  end

  describe '.log_node' do
    context 'when structured logging is enabled' do
      it 'logs node execution with all parameters' do
        expect(FsLogger).to receive(:workflow_exec)

        described_class.log_node(:condition, @ticket, @workflow, wf_node, event_id) do |builder|
          builder.status(200)
                 .action('test_action')
                 .node_data({ test: 'data' })
        end
      end

      it 'logs node execution without a block' do
        expect(FsLogger).to receive(:workflow_exec)

        described_class.log_node(:condition, @ticket, @workflow, wf_node, event_id)
      end

      it 'handles errors gracefully' do
        allow(FsLogger).to receive(:workflow_exec).and_raise(StandardError)
        expect(Rails.logger).to receive(:error).at_least(:once)

        result = described_class.log_node(:condition, @ticket, @workflow, wf_node, event_id) do |builder|
          builder.status(200)
        end

        expect(result).to be_nil
      end
    end
  end

  describe '.log_node_error' do
    it 'logs node error with internal server error status' do
      expect(FsLogger).to receive(:workflow_exec)

      described_class.log_node_error(:condition, @ticket, @workflow, wf_node, event_id)
    end
  end

  describe '#set_node_context' do
    let(:builder) { described_class.new }

    it 'sets node context with all parameters' do
      builder.set_node_context(:condition, @workflow, wf_node, event_id)
      exec_log = builder.instance_variable_get(:@exec_log)
      expect(exec_log).to include(:nt)
      expect(exec_log).to include(:ev)
      expect(exec_log[:nt]).to eq(:condition)
    end

    it 'uses workflow id and name when workflow is not a loop block' do
      builder.set_node_context(:web_request, @workflow, wf_node, event_id)
      exec_log = builder.instance_variable_get(:@exec_log)
      expect(exec_log[:wid]).to eq(@workflow.id)
      expect(exec_log[:wn]).to eq(@workflow.name)
    end

    context 'when workflow is a loop block' do
      before_all do
        loop_wf_node_const = Workflow::SubflowDef::TYPES[:for_loop]
        @loop_block_workflow = create_consolidated_subflow(
          name: 'Loop Block Name',
          description: '',
          status: Workflow::STATES[:active],
          position: 1,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          additional_config: { loop_wf_node_const => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
          workspace_id: Workspace.current.display_id,
          workflow_type: Workflow::TYPES[:loop_block],
          events: [],
          subflow_defs: [{
            wf_node: loop_wf_node_const,
            flow: { loop_wf_node_const => 40001 },
            nodes: [{ wf_node: 40001, data: { actions: [{ name: 'impact', value: 3 }] }, label: 'set impact' }]
          }]
        )
        @parent_workflow = create_consolidated_workflow(
          name: 'Main Workflow Title',
          description: '',
          status: Workflow::STATES[:active],
          position: 1,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          workflow_type: nil,
          workspace_id: Workspace.current.display_id,
          additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
          events: [{
            wf_node: 1,
            data: {},
            flow: { 1 => 40001 },
            label: 'Trigger',
            nodes: [{ wf_node: 40001, data: { target: 'ticket', actions: [] }, label: 'Action' }]
          }]
        )
        configure_loop_node(@parent_workflow.events.first, @loop_block_workflow)
        @parent_workflow.reload
      end

      before do
        allow(account).to receive(:loop_blocks_enabled?).and_return(true)
      end

      it 'uses parent workflow id and name when workflow is a loop block so filtering by workflow title works' do
        builder.set_node_context(:web_request, @loop_block_workflow, wf_node, event_id)
        exec_log = builder.instance_variable_get(:@exec_log)

        expect(exec_log[:wid]).to eq(@parent_workflow.id)
        expect(exec_log[:wn]).to eq('Main Workflow Title')
      end

      it 'falls back to given workflow when loop block but parent mapping is not found' do
        # Orphan loop workflow: no parent has a node mapping to it, so find_by returns nil
        orphan_loop = create_consolidated_subflow(
          name: 'Orphan Loop Name',
          description: '',
          status: Workflow::STATES[:active],
          position: 1,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          additional_config: { Workflow::SubflowDef::TYPES[:for_loop] => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
          workspace_id: Workspace.current.display_id,
          workflow_type: Workflow::TYPES[:loop_block],
          events: [],
          subflow_defs: [{
            wf_node: Workflow::SubflowDef::TYPES[:for_loop],
            flow: { Workflow::SubflowDef::TYPES[:for_loop] => 40001 },
            nodes: [{ wf_node: 40001, data: { actions: [] }, label: 'Action' }]
          }]
        )

        builder.set_node_context(:web_request, orphan_loop, wf_node, event_id)
        exec_log = builder.instance_variable_get(:@exec_log)

        expect(exec_log[:wid]).to eq(orphan_loop.id)
        expect(exec_log[:wn]).to eq('Orphan Loop Name')
      end
    end

    it 'handles errors gracefully' do
      allow(@workflow).to receive(:id).and_raise(StandardError)
      expect(Rails.logger).to receive(:error)
      builder.set_node_context(:condition, @workflow, wf_node, event_id)
      expect(builder.instance_variable_get(:@exec_log)).not_to include(:wid)
    end
  end

  describe '#root_workflow_for_log' do
    let(:builder) { described_class.new }

    it 'returns the same workflow when workflow does not respond to loop_block?' do
      workflow = double('Workflow', id: 1, name: 'Test')
      allow(workflow).to receive(:respond_to?).with(:loop_block?).and_return(false)

      result = builder.send(:root_workflow_for_log, workflow)

      expect(result).to eq(workflow)
    end

    it 'returns the same workflow when workflow is not a loop block' do
      workflow = double('Workflow', id: 1, name: 'Test', loop_block?: false)

      result = builder.send(:root_workflow_for_log, workflow)

      expect(result).to eq(workflow)
    end

    it 'returns parent workflow when workflow is a loop block and mapping exists' do
      parent_workflow = double('Workflow', id: 100, name: 'Main Workflow')
      loop_block_workflow = double('Workflow', id: 200, loop_block?: true)
      allow(loop_block_workflow).to receive(:respond_to?).with(:loop_block?).and_return(true)
      parent_node = double('WorkflowNode', workflow: parent_workflow)
      node_mapping = double('WorkflowNodeMapping', node: parent_node)

      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:loop_blocks_enabled?).and_return(true)
      allow(Workflow::WorkflowNodeMapping).to receive(:find_by).with(account_id: account.id, subflow_id: 200).and_return(node_mapping)

      result = builder.send(:root_workflow_for_log, loop_block_workflow)

      expect(result).to eq(parent_workflow)
    end
  end

  describe '#set_evaluate_on_context' do
    let(:builder) { described_class.new }

    it 'sets evaluate on context with all parameters' do
      builder.set_evaluate_on_context(@ticket)
      expect(builder.instance_variable_get(:@exec_log)).to include(
        mid: @ticket.id,
        mtp: 'Helpdesk::Ticket'
      )
    end

    it 'handles errors gracefully' do
      allow(@ticket).to receive(:id).and_raise(StandardError)
      expect(Rails.logger).to receive(:error).with(/Error in set_evaluate_on_context/)

      builder.set_evaluate_on_context(@ticket)
      expect(builder.instance_variable_get(:@exec_log)).not_to include(:mid, :mtp)
    end
  end

  describe '#print_path' do
    let(:builder) { described_class.new }

    before do
      Thread.current[:wf_path] = +'test_path'  # Initialize as unfrozen string
    end

    after do
      Thread.current[:wf_path] = nil
    end

    it 'includes path in log when print_path is true' do
      builder.print_path(true)
      expect(builder.instance_variable_get(:@exec_log)).to include(p: 'test_path')
    end

    it 'does not include path when print_path is false' do
      builder.print_path(false)
      expect(builder.instance_variable_get(:@exec_log)).not_to include(:p)
    end
  end

  describe '#build' do
    let(:builder) { described_class.new }

    it 'builds json format log' do
      expect(FsLogger).to receive(:workflow_exec)

      builder.build(:json)
    end

    it 'builds json format log' do
      expect(FsLogger).not_to receive(:workflow_exec)

      builder.build(:string)
    end

    it 'handles errors gracefully' do
      allow(FsLogger).to receive(:workflow_exec).and_raise(StandardError)
      expect(Rails.logger).to receive(:error)

      result = builder.build(:json)
      expect(result).to be_nil
    end
  end

  describe '#set_if_present' do
    let(:builder) { described_class.new }

    it 'sets value when present' do
      builder.set_if_present(:test_key, 'test_value')
      expect(builder.instance_variable_get(:@exec_log)).to include(test_key: 'test_value')
    end

    it 'does not set value when nil' do
      builder.set_if_present(:test_key, nil)
      expect(builder.instance_variable_get(:@exec_log)).not_to include(:test_key)
    end
  end

  describe '#append_path' do
    let(:builder) { described_class.new }

    before do
      Thread.current[:wf_path] = +''  # Initialize as unfrozen string
    end

    after do
      Thread.current[:wf_path] = nil
    end

    it 'appends node type to path' do
      builder.send(:append_path, :condition)
      expect(Thread.current[:wf_path]).to eq(Workflow::NodeTypes::CONDITION)
    end
  end

  describe '#set_thread_context' do
    let(:builder) { described_class.new }

    it 'sets thread context with account and execution details' do
      builder.send(:set_thread_context)
      expect(builder.instance_variable_get(:@exec_log)).to include(
        a: account.id,
        jid: process_id
      )
    end

    it 'handles errors gracefully' do
      allow(Account).to receive(:current).and_raise(StandardError)
      expect(Rails.logger).to receive(:error).with(/Error in set_thread_context/).at_least(:once)

      builder.send(:set_thread_context)
      expect(builder.instance_variable_get(:@exec_log)).to be_empty
    end
  end

  describe 'WorkflowNodeLogging' do
    let(:test_class) do
      Class.new do
        include Concerns::WorkflowNodeLogging
        attr_accessor :execution_job_id
      end
    end
    let(:test_instance) { test_class.new }

    before do
      allow(Current).to receive(:wf_locked).and_return(nil)
      test_instance.execution_job_id = 'test_job_id'
      allow_any_instance_of(Workflow::ExecutionJobTracker).to receive(:load_job_id).and_return('test_job_id')
    end

    describe '#log_node_execution' do
      it 'logs node execution when structured logging is enabled' do
        expect(WorkflowExecutionLogsBuilder).to receive(:log_node).with(
          :condition, @ticket, @workflow, wf_node, event_id, false
        )

        test_instance.send(:log_node_execution, node_type: :condition, evaluate_on: @ticket, workflow: @workflow, wf_node: wf_node,
          status: 200, action: 'test_action', data: { test: 'data' }, event_id: event_id)
      end

      it 'handles errors gracefully in log_node' do
        allow(WorkflowExecutionLogsBuilder).to receive(:new).and_raise(StandardError.new("Test error"))
        expect(Rails.logger).to receive(:error).with(/\[WorkflowExecutionLog\] Error in log_node: Test error/)

        result = test_instance.send(:log_node_execution, node_type: :condition, evaluate_on: @ticket, workflow: @workflow, wf_node: wf_node,
          status: 200, action: 'test_action', data: { test: 'data' }, event_id: event_id)
        expect(result).to be_nil
      end
    end

    describe '#log_node_error' do
      it 'logs node error when structured logging is enabled' do
        expect(WorkflowExecutionLogsBuilder).to receive(:log_node_error).with(
          :condition, @ticket, @workflow, wf_node, event_id
        )

        test_instance.send(:log_node_error, :condition, @ticket, @workflow, wf_node, event_id: event_id)
      end
    end

    describe '#log_event_begins' do
      it 'logs event beginning with execution job id when er_wf_execution_job_id flag is disabled' do
        expect(WorkflowExecutionLogsBuilder).to receive(:log_node).with(
          :event, @ticket, @workflow, wf_node, event_id, false
        )

        test_instance.send(:log_event_begins, @ticket, @workflow, wf_node, { test: 'data' }, event_id: event_id)
        expect(Thread.current[:ev_jid]).to eq('test_job_id')
        expect(Thread.current[:wf_path]).to eq('')
      end

      it 'generates new job id if execution_job_id is not set' do
        test_instance.execution_job_id = nil
        expect(SecureRandom).to receive(:uuid).and_return('new_job_id')
        expect(WorkflowExecutionLogsBuilder).to receive(:log_node)

        test_instance.send(:log_event_begins, @ticket, @workflow, wf_node, { test: 'data' })
        expect(Thread.current[:ev_jid]).to eq('new_job_id')
      end

      it 'logs event beginning with execution job id when er_wf_execution_job_id flag is enabled' do
        allow_any_instance_of(Account).to receive(:er_wf_execution_job_id?).and_return(true)
        expect(WorkflowExecutionLogsBuilder).to receive(:log_node).with(
          :event, @ticket, @workflow, wf_node, event_id, false
        )

        test_instance.send(:log_event_begins, @ticket, @workflow, wf_node, { test: 'data' }, event_id: event_id)
        expect(Thread.current[:ev_jid]).to eq('test_job_id')
        expect(Thread.current[:wf_path]).to eq('')
      end
    end

    describe '#log_event_ends' do
      it 'logs event completion when workflow is not locked' do
        expect(WorkflowExecutionLogsBuilder).to receive(:log_node).with(
          :event_ends, @ticket, @workflow, wf_node, event_id, true
        )

        test_instance.send(:log_event_ends, @ticket, @workflow, wf_node, event_id: event_id)
      end

      it 'does not log when workflow is locked' do
        allow(Current).to receive(:wf_locked).and_return(true)
        expect(WorkflowExecutionLogsBuilder).not_to receive(:log_node)

        test_instance.send(:log_event_ends, @ticket, @workflow, wf_node)
      end
    end
  end
end
