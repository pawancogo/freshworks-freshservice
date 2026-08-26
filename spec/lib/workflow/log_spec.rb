# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Workflow::Log, type: :unit do
  include WorkflowsHelper

  let(:log) { described_class.new }

  describe '#update_loop_block_details' do
    let(:account) { @account }
    let(:loop_wf_node) { Workflow::SubflowDef::TYPES[:for_loop] }

    before_all do
      @account = @account.make_current
      ActsAsTenant.current_tenant = @account
      @account.features.workflow.create
      @account.enable_er_wf_loop_node!

      loop_wf_node_const = Workflow::SubflowDef::TYPES[:for_loop]
      # Create loop block workflow (real record)
      loop_workflow_hash = {
        name: 'Loop Block Workflow',
        description: '',
        status: Workflow::STATES[:active],
        position: 1,
        module_id: Workflow::WF_MODULES_LIST['ticket'],
        additional_config: { loop_wf_node_const => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        workspace_id: Workspace.current.display_id,
        workflow_type: Workflow::TYPES[:loop_block],
        subflow_defs: [{
          wf_node: loop_wf_node_const,
          flow: { loop_wf_node_const => 40001 },
          nodes: [
            { wf_node: 40001, data: { actions: [{ name: 'impact', value: 3 }] }, label: 'set impact as high' }
          ]
        }]
      }
      @loop_block_workflow = create_consolidated_subflow(loop_workflow_hash)

      # Create parent workflow with one event and one node (real record)
      parent_workflow_hash = {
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
          data: { events: [{ name: 'ticket_action', value: 'create' }] },
          flow: { 1 => 40001 },
          label: 'Trigger Event',
          nodes: [
            { wf_node: 40001, data: { target: 'ticket', actions: [{ name: 'impact', value: 3 }] }, label: 'Set impact' }
          ]
        }]
      }
      @parent_workflow = create_consolidated_workflow(parent_workflow_hash)
      configure_loop_node(@parent_workflow.events.first, @loop_block_workflow)
      @parent_workflow.reload
      @loop_node = @parent_workflow.nodes.find_by(wf_node: loop_wf_node_const)
    end

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:er_wf_loop_node?).and_return(true)
      allow(log).to receive(:generate_webrequest_logs).and_return(true)
    end

    it 'sets workflow_title to parent workflow name so logs can be filtered by main workflow title' do
      log.set_central_properties(
        {
          'workflow_id' => @loop_block_workflow.id,
          'loop_node_id' => @loop_node.id,
          'timestamp' => Time.now.to_i,
          'node_data' => '{}'
        },
        'Helpdesk::Ticket',
        'Loop Block Workflow Name',
        'Web Request',
        99,
        { 'status' => 'success', 'system_message' => 'OK' },
        SecureRandom.uuid,
        'TKT-1',
        'webrequest',
        nil
      )

      expect(log.workflow_title).to eq('Main Workflow Title')
      expect(log.workflow_id).to eq(@parent_workflow.id)
      expect(log.loop_block_title).to eq(@loop_node.label)
      expect(log.loop_block).to eq(true)
      expect(log.loop_block_id).to eq(@loop_block_workflow.id)
    end

    it 'does not update workflow_title when workflow is not a loop block' do
      # Use the parent workflow (event-based), which is not a loop block
      regular_workflow_id = @parent_workflow.id
      expect(Account.current.workflows.find_by(id: regular_workflow_id).loop_block?).to be_falsey

      log.set_central_properties(
        {
          'workflow_id' => regular_workflow_id,
          'timestamp' => Time.now.to_i,
          'node_data' => '{}'
        },
        'Helpdesk::Ticket',
        'Regular Workflow Name',
        'Action',
        99,
        { 'status' => 'success', 'system_message' => 'OK' },
        SecureRandom.uuid,
        'TKT-1',
        'action',
        nil
      )

      expect(log.workflow_title).to eq('Regular Workflow Name')
      expect(log.loop_block).to be_nil
    end

    it 'does not update loop block details when loop_node_id is missing and logs message' do
      allow(Rails.logger).to receive(:info)
      expect(Rails.logger).to receive(:info).with(/insufficient or invalid loop_block details, skipping execution logs/).at_least(:once)

      log.set_central_properties(
        {
          'workflow_id' => @loop_block_workflow.id,
          'loop_node_id' => nil,
          'timestamp' => Time.now.to_i,
          'node_data' => '{}'
        },
        'Helpdesk::Ticket',
        'Loop Block Workflow Name',
        'Web Request',
        99,
        { 'status' => 'success', 'system_message' => 'OK' },
        SecureRandom.uuid,
        'TKT-1',
        'webrequest',
        nil
      )

      expect(log.workflow_title).to eq('Loop Block Workflow Name')
      expect(log.loop_block).to be_nil
    end

    it 'does not update loop block details when loop_block_node is not found' do
      allow(Rails.logger).to receive(:info)
      expect(Rails.logger).to receive(:info).with(/insufficient or invalid loop_block details, skipping execution logs/).at_least(:once)

      non_existent_node_id = 999_999
      log.set_central_properties(
        {
          'workflow_id' => @loop_block_workflow.id,
          'loop_node_id' => non_existent_node_id,
          'timestamp' => Time.now.to_i,
          'node_data' => '{}'
        },
        'Helpdesk::Ticket',
        'Loop Block Workflow Name',
        'Web Request',
        99,
        { 'status' => 'success', 'system_message' => 'OK' },
        SecureRandom.uuid,
        'TKT-1',
        'webrequest',
        nil
      )

      expect(log.workflow_title).to eq('Loop Block Workflow Name')
      expect(log.loop_block).to be_nil
    end

    it 'sets workflow_title to loop_block_node.workflow.name when loop block details are valid' do
      # Ensure we hit the full update_loop_block_details path including line 91
      allow(Account).to receive(:current).and_return(account)
      workflows_scope = double('workflows')
      allow(workflows_scope).to receive(:find_by).with(id: @loop_block_workflow.id).and_return(@loop_block_workflow)
      allow(account).to receive(:workflows).and_return(workflows_scope)
      allow(@loop_block_workflow).to receive(:loop_block?).and_return(true)
      allow(Workflow::WorkflowNode).to receive(:find_by).with(account_id: account.id, id: @loop_node.id).and_return(@loop_node)
      allow(@loop_node).to receive(:label).and_return('Loop Label')
      allow(@loop_node).to receive(:workflow_id).and_return(@parent_workflow.id)
      parent_workflow_double = double('Workflow', name: 'Main Workflow Title')
      allow(@loop_node).to receive(:workflow).and_return(parent_workflow_double)

      log.workflow_id = @loop_block_workflow.id
      log.workflow_title = 'Loop Block Workflow Name'
      log.update_loop_block_details(
        'workflow_id' => @loop_block_workflow.id,
        'loop_node_id' => @loop_node.id,
        'timestamp' => Time.now.to_i,
        'node_data' => '{}'
      )

      expect(log.workflow_title).to eq('Main Workflow Title')
      expect(log.loop_block).to eq(true)
      expect(log.loop_block_title).to eq('Loop Label')
      expect(log.workflow_id).to eq(@parent_workflow.id)
    end
  end

  describe '#update_subflow_details (subflow inside loop block)' do
    let(:account) { @account }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:er_subflows?).and_return(true)
      allow(account).to receive(:er_wf_loop_node?).and_return(true)
    end

    def invoke_log_for_subflow(meta_workflow_id:, subflow_node_id:)
      log.set_central_properties(
        {
          'workflow_id' => meta_workflow_id,
          'subflow_node_id' => subflow_node_id,
          'timestamp' => Time.now.to_i,
          'node_data' => '{}'
        },
        'Helpdesk::Ticket',
        'Executed Subflow Definition Name',
        'Test node',
        99,
        { 'status' => 'success', 'system_message' => 'OK' },
        SecureRandom.uuid,
        'TKT-1',
        'noop_test_node_for_logs',
        nil
      )
    end

    it 'sets workflow_title to main parent workflow when subflow node belongs to a loop-block workflow' do
      subflow_definition = double('SubflowDefinitionWorkflow', id: 10_001, subflow?: true, loop_block?: false)
      loop_block_wf = double('LoopBlockWorkflow', id: 10_002, loop_block?: true, name: 'Loop Block Workflow - 424242')
      main_wf = double('MainWorkflow', id: 10_003, name: 'Main Workflow Title')
      loop_node_on_main = double('LoopNodeOnMain', workflow: main_wf)
      mapping = double('WorkflowNodeMapping', node: loop_node_on_main)
      subflow_node = double('SubflowWorkflowNode', id: 55, workflow: loop_block_wf)

      workflows_relation = double('WorkflowsRelation')
      allow(account).to receive(:workflows).and_return(workflows_relation)
      allow(workflows_relation).to receive(:find).with(10_001).and_return(subflow_definition)
      allow(workflows_relation).to receive(:find_by).with(id: 10_001).and_return(subflow_definition)
      allow(Workflow::WorkflowNode).to receive(:find_by).with(account_id: account.id, id: 55).and_return(subflow_node)
      allow(Workflow::WorkflowNodeMapping).to receive(:find_by).with(
        account_id: account.id, subflow_id: 10_002
      ).and_return(mapping)

      invoke_log_for_subflow(meta_workflow_id: 10_001, subflow_node_id: 55)

      expect(log.workflow_id).to eq(10_003)
      expect(log.workflow_title).to eq('Main Workflow Title')
      expect(log.subflow).to eq(true)
      expect(log.subflow_id).to eq(10_001)
      expect(log.subflow_title).to eq('Executed Subflow Definition Name')
    end

    it 'uses subflow_node.workflow directly when that workflow is not a loop block' do
      subflow_definition = double('SubflowDefinitionWorkflow', id: 20_001, subflow?: true, loop_block?: false)
      parent_wf = double('ParentWorkflow', id: 20_002, loop_block?: false, name: 'Parent Event Workflow')
      subflow_node = double('SubflowWorkflowNode', id: 66, workflow: parent_wf)

      workflows_relation = double('WorkflowsRelation')
      allow(account).to receive(:workflows).and_return(workflows_relation)
      allow(workflows_relation).to receive(:find).with(20_001).and_return(subflow_definition)
      allow(workflows_relation).to receive(:find_by).with(id: 20_001).and_return(subflow_definition)
      allow(Workflow::WorkflowNode).to receive(:find_by).with(account_id: account.id, id: 66).and_return(subflow_node)
      expect(Workflow::WorkflowNodeMapping).not_to receive(:find_by)

      invoke_log_for_subflow(meta_workflow_id: 20_001, subflow_node_id: 66)

      expect(log.workflow_id).to eq(20_002)
      expect(log.workflow_title).to eq('Parent Event Workflow')
      expect(log.subflow).to eq(true)
    end

    it 'falls back to loop-block workflow name when WorkflowNodeMapping is missing' do
      subflow_definition = double('SubflowDefinitionWorkflow', id: 30_001, subflow?: true, loop_block?: false)
      loop_block_wf = double('LoopBlockWorkflow', id: 30_002, loop_block?: true, name: 'Loop Block Workflow - 777')
      subflow_node = double('SubflowWorkflowNode', id: 77, workflow: loop_block_wf)

      workflows_relation = double('WorkflowsRelation')
      allow(account).to receive(:workflows).and_return(workflows_relation)
      allow(workflows_relation).to receive(:find).with(30_001).and_return(subflow_definition)
      allow(workflows_relation).to receive(:find_by).with(id: 30_001).and_return(subflow_definition)
      allow(Workflow::WorkflowNode).to receive(:find_by).with(account_id: account.id, id: 77).and_return(subflow_node)
      allow(Workflow::WorkflowNodeMapping).to receive(:find_by).with(
        account_id: account.id, subflow_id: 30_002
      ).and_return(nil)

      invoke_log_for_subflow(meta_workflow_id: 30_001, subflow_node_id: 77)

      expect(log.workflow_id).to eq(30_002)
      expect(log.workflow_title).to eq('Loop Block Workflow - 777')
      expect(log.subflow).to eq(true)
    end
  end
end
