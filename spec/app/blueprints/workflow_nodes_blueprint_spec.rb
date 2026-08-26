# frozen_string_literal: true

require 'spec_helper'

RSpec.describe WorkflowNodesBlueprint, type: :unit do
  describe 'associated_skeleton view' do
    let(:workspace) { double('Workspace', display_id: 5, id: 42) }
    let(:workflow) { double('Workflow', workspace: workspace) }
    let(:obj) do
      double('WorkflowNode',
             id: 99,
             created_at: Time.current,
             updated_at: Time.current,
             label: 'Node',
             wf_node: 40001,
             wf_event_id: 1,
             additional_config: nil,
             workspace: workspace,
             workflow: workflow)
    end

    shared_examples 'workflow node associated_skeleton workspace_id mapping' do
      context 'when er_wf_node_ws_display_id is enabled' do
        before { Account.current.enable_er_wf_node_ws_display_id! }

        after { Account.current.clear_er_wf_node_ws_display_id! }

        it 'exposes workspace_id as workspace display_id' do
          json = WorkflowNodesBlueprint.render_as_hash(obj, view: :associated_skeleton)
          expect(json[:workspace_id]).to eq(5)
          expect(Account.current.er_wf_node_ws_display_id?).to be true
        end
      end

      context 'when er_wf_node_ws_display_id is disabled' do
        before { Account.current.clear_er_wf_node_ws_display_id! }

        it 'exposes workspace_id as workspace.id' do
          json = WorkflowNodesBlueprint.render_as_hash(obj, view: :associated_skeleton)
          expect(json[:workspace_id]).to eq(42)
          expect(Account.current.er_wf_node_ws_display_id?).to be false
        end
      end
    end

    context 'when account mode is MSP', account_mode: :msp do
      include_examples 'workflow node associated_skeleton workspace_id mapping'
    end

    context 'when account mode is ITSM', account_mode: :itsm do
      around do |example|
        previous_account = Account.current
        previous_tenant = ActsAsTenant.current_tenant
        previous_account_id_for_spec_helper = previous_account&.id
        begin
          @account = Account.itsm.first.make_current
          ActsAsTenant.current_tenant = @account
          example.run
        ensure
          previous_account&.make_current
          ActsAsTenant.current_tenant = previous_tenant
          @account = Account.fetch_by_id(previous_account_id_for_spec_helper) if previous_account_id_for_spec_helper
        end
      end

      include_examples 'workflow node associated_skeleton workspace_id mapping'
    end

    it 'maps workspace_id to workspace.id when Account.current is nil' do
      allow(Account).to receive(:current).and_return(nil)
      json = WorkflowNodesBlueprint.render_as_hash(obj, view: :associated_skeleton)
      expect(json[:workspace_id]).to eq(42)
    end
  end

  describe 'config_export view' do
    let(:workflow) { double('Workflow', module_type: 'ticket', subflow_defs: []) }
    let(:node_mapping) { double('NodeMapping', subflow_id: 7, workflow: workflow) }

    it 'includes subflow when wf_node is in subflow constants' do
      stub_const('Workflow::WORKFLOW_CONSTANTS', { subflow: [90001], loop_block: [] })

      obj = double('WorkflowNode',
                   label: 'My Node',
                   wf_node: 90001,
                   data: { foo: 'bar' },
                   additional_config: { baz: 'qux' },
                   node_mapping: node_mapping,
                   workflow: workflow)

      json = WorkflowNodesBlueprint.render_as_hash(obj, { view: :config_export, root: nil })

      expect(json[:label]).to eq('My Node')
      expect(json[:wf_node]).to eq(90001)
      expect(json[:data]).to eq({ foo: 'bar' })
      expect(json[:additional_config]).to eq({ baz: 'qux' })

      expect(json[:subflow]).to eq({ id: 7, configuration_name: 'TicketSubflowConfiguration' })
    end

    it 'reads id from node_mapping.subflow_id' do
      stub_const('Workflow::WORKFLOW_CONSTANTS', { subflow: [90001], loop_block: [] })
      expect(node_mapping).to receive(:subflow_id).and_return(7)

      obj = double('WorkflowNode',
                   label: 'My Node',
                   wf_node: 90001,
                   data: {},
                   additional_config: {},
                   node_mapping: node_mapping,
                   workflow: workflow)

      expect(obj).to receive(:node_mapping).and_return(node_mapping)

      json = WorkflowNodesBlueprint.render_as_hash(obj, { view: :config_export, root: nil })
      expect(json[:subflow][:id]).to eq(7)
    end

    it 'omits subflow when wf_node is not in subflow constants' do
      stub_const('Workflow::WORKFLOW_CONSTANTS', { subflow: [91000], loop_block: [] })

      obj = double('WorkflowNode',
                   label: 'Other Node',
                   wf_node: 12345,
                   data: {},
                   additional_config: {},
                   node_mapping: node_mapping,
                   workflow: workflow)

      json = WorkflowNodesBlueprint.render_as_hash(obj, { view: :config_export, root: nil })

      expect(json[:label]).to eq('Other Node')
      expect(json.key?(:subflow)).to be false
    end

    it 'includes loop_block when wf_node is in loop_block constants' do
      stub_const('Workflow::WORKFLOW_CONSTANTS', { subflow: [], loop_block: [90002] })

      loop_workflow = double('LoopWorkflow', id: 123)
      allow(loop_workflow).to receive(:name=)
      account = double('Account', workflows: double('Workflows'))
      allow(account.workflows).to receive(:find_by).with(id: 7).and_return(loop_workflow)

      # Set up subflow_defs with loop_data
      subflow_def = double('SubflowDef', loop_data: {
        parent_type: 'ticket',
        name: 'test_field'
      })
      allow(subflow_def).to receive(:[]).with(:loop_data).and_return({
        parent_type: 'ticket',
        name: 'test_field'
      })
      allow(workflow).to receive(:subflow_defs).and_return([subflow_def])

      obj = double('WorkflowNode',
                   label: 'Loop Node',
                   wf_node: 90002,
                   data: { foo: 'bar' },
                   additional_config: { baz: 'qux' },
                   node_mapping: node_mapping,
                   account: account,
                   workflow: workflow)

      # Mock the WorkflowBlueprint.render_as_hash call
      allow(WorkflowBlueprint).to receive(:render_as_hash)
        .with(loop_workflow, view: :config_export)
        .and_return({ id: 123, name: 'Test Loop Workflow' })

      json = WorkflowNodesBlueprint.render_as_hash(obj, { view: :config_export, root: nil })

      expect(json[:label]).to eq('Loop Node')
      expect(json[:wf_node]).to eq(90002)
      expect(json[:data]).to eq({ foo: 'bar' })
      expect(json[:additional_config]).to eq({ baz: 'qux' })

      expect(json[:loop_block]).to eq({
        id: 123,
        wf_node: 90002,
        loop_hash: { id: 123, name: 'Test Loop Workflow' }
      })
    end

    it 'finds loop_workflow using node_mapping.subflow_id' do
      stub_const('Workflow::WORKFLOW_CONSTANTS', { subflow: [], loop_block: [90002] })

      loop_workflow = double('LoopWorkflow', id: 456)
      allow(loop_workflow).to receive(:name=)
      account = double('Account', workflows: double('Workflows'))
      expect(account.workflows).to receive(:find_by).with(id: 7).and_return(loop_workflow)

      # Set up subflow_defs with loop_data
      subflow_def = double('SubflowDef', loop_data: {
        parent_type: 'ticket',
        name: 'test_field'
      })
      allow(subflow_def).to receive(:[]).with(:loop_data).and_return({
        parent_type: 'ticket',
        name: 'test_field'
      })
      allow(workflow).to receive(:subflow_defs).and_return([subflow_def])

      obj = double('WorkflowNode',
                   label: 'Loop Node',
                   wf_node: 90002,
                   data: {},
                   additional_config: {},
                   node_mapping: node_mapping,
                   account: account,
                   workflow: workflow)

      allow(WorkflowBlueprint).to receive(:render_as_hash)
        .with(loop_workflow, view: :config_export)
        .and_return({ id: 456, name: 'Another Loop Workflow' })

      json = WorkflowNodesBlueprint.render_as_hash(obj, { view: :config_export, root: nil })
      expect(json[:loop_block][:id]).to eq(456)
      expect(json[:loop_block][:loop_hash]).to eq({ id: 456, name: 'Another Loop Workflow' })
    end

    it 'omits loop_block when wf_node is not in loop_block constants' do
      stub_const('Workflow::WORKFLOW_CONSTANTS', { subflow: [], loop_block: [91000] })

      obj = double('WorkflowNode',
                   label: 'Other Node',
                   wf_node: 12345,
                   data: {},
                   additional_config: {},
                   node_mapping: node_mapping)

      json = WorkflowNodesBlueprint.render_as_hash(obj, { view: :config_export, root: nil })

      expect(json[:label]).to eq('Other Node')
      expect(json.key?(:loop_block)).to be false
    end

    # Additional coverage for lines 29, 30, 31, 32, 33, 35, 36, 38
    it 'covers loop_block field with reader parent_type' do
      stub_const('Workflow::WORKFLOW_CONSTANTS', { subflow: [], loop_block: [90002] })

      loop_workflow = double('LoopWorkflow', id: 123, name: 'Test Loop Workflow')
      allow(loop_workflow).to receive(:name=)
      account = double('Account', workflows: double('Workflows'))
      allow(account.workflows).to receive(:find_by).with(id: 7).and_return(loop_workflow)

      # Set up subflow_defs with loop_data for reader parent_type
      subflow_def = double('SubflowDef', loop_data: {
        parent_type: 'reader',
        evaluate_on: 1
      })
      allow(subflow_def).to receive(:[]).with(:loop_data).and_return({
        parent_type: 'reader',
        evaluate_on: 1
      })
      allow(workflow).to receive(:subflow_defs).and_return([subflow_def])

      # Mock nodes.find_by to return a reader node
      reader_node = double('ReaderNode',
                          id: 456,
                          data: {
                            evaluate_type: 'custom_objects',
                            evaluate_on: 123
                          })
      allow(workflow).to receive(:nodes).and_return(double(find_by: reader_node))

      # Mock business_objects.find_by
      business_object = double('BusinessObject', api_name: 'test_api')
      allow(Itil::BusinessObject).to receive(:find_by).with(id: 123).and_return(business_object)

      obj = double('WorkflowNode',
                   label: 'Loop Node',
                   wf_node: 90002,
                   data: {},
                   additional_config: {},
                   node_mapping: node_mapping,
                   account: account,
                   workflow: workflow)

      allow(WorkflowBlueprint).to receive(:render_as_hash)
        .with(loop_workflow, view: :config_export)
        .and_return({ id: 123, name: 'Test Loop Workflow' })

      json = WorkflowNodesBlueprint.render_as_hash(obj, { view: :config_export, root: nil })

      expect(json[:loop_block]).to be_present
      expect(json[:loop_block][:id]).to eq(123)
      expect(json[:loop_block][:wf_node]).to eq(90002)
    end

    it 'covers loop_block field with non-reader parent_type' do
      stub_const('Workflow::WORKFLOW_CONSTANTS', { subflow: [], loop_block: [90002] })

      loop_workflow = double('LoopWorkflow', id: 123, name: 'Test Loop Workflow')
      allow(loop_workflow).to receive(:name=)
      account = double('Account', workflows: double('Workflows'))
      allow(account.workflows).to receive(:find_by).with(id: 7).and_return(loop_workflow)

      # Set up subflow_defs with loop_data for non-reader parent_type
      subflow_def = double('SubflowDef', loop_data: {
        parent_type: 'ticket',
        name: 'test_field'
      })
      allow(subflow_def).to receive(:[]).with(:loop_data).and_return({
        parent_type: 'ticket',
        name: 'test_field'
      })
      allow(workflow).to receive(:subflow_defs).and_return([subflow_def])

      obj = double('WorkflowNode',
                   label: 'Loop Node',
                   wf_node: 90002,
                   data: {},
                   additional_config: {},
                   node_mapping: node_mapping,
                   account: account,
                   workflow: workflow)

      allow(WorkflowBlueprint).to receive(:render_as_hash)
        .with(loop_workflow, view: :config_export)
        .and_return({ id: 123, name: 'Test Loop Workflow' })

      json = WorkflowNodesBlueprint.render_as_hash(obj, { view: :config_export, root: nil })

      expect(json[:loop_block]).to be_present
      expect(json[:loop_block][:id]).to eq(123)
    end

    it 'covers loop_block field when loop_data is nil' do
      stub_const('Workflow::WORKFLOW_CONSTANTS', { subflow: [], loop_block: [90002] })

      loop_workflow = double('LoopWorkflow', id: 123, name: 'Test Loop Workflow')
      allow(loop_workflow).to receive(:name=)
      account = double('Account', workflows: double('Workflows'))
      allow(account.workflows).to receive(:find_by).with(id: 7).and_return(loop_workflow)

      # Set up subflow_defs with nil loop_data
      subflow_def = double('SubflowDef', loop_data: nil)
      allow(subflow_def).to receive(:[]).with(:loop_data).and_return(nil)
      allow(workflow).to receive(:subflow_defs).and_return([subflow_def])

      obj = double('WorkflowNode',
                   label: 'Loop Node',
                   wf_node: 90002,
                   data: {},
                   additional_config: {},
                   node_mapping: node_mapping,
                   account: account,
                   workflow: workflow)

      allow(WorkflowBlueprint).to receive(:render_as_hash)
        .with(loop_workflow, view: :config_export)
        .and_return({ id: 123, name: 'Test Loop Workflow' })

      json = WorkflowNodesBlueprint.render_as_hash(obj, { view: :config_export, root: nil })

      expect(json[:loop_block]).to be_present
    end

    it 'covers loop_block field when loop_data is blank' do
      stub_const('Workflow::WORKFLOW_CONSTANTS', { subflow: [], loop_block: [90002] })

      loop_workflow = double('LoopWorkflow', id: 123, name: 'Test Loop Workflow')
      allow(loop_workflow).to receive(:name=)
      account = double('Account', workflows: double('Workflows'))
      allow(account.workflows).to receive(:find_by).with(id: 7).and_return(loop_workflow)

      # Set up subflow_defs with empty loop_data
      subflow_def = double('SubflowDef', loop_data: {})
      allow(subflow_def).to receive(:[]).with(:loop_data).and_return({})
      allow(workflow).to receive(:subflow_defs).and_return([subflow_def])

      obj = double('WorkflowNode',
                   label: 'Loop Node',
                   wf_node: 90002,
                   data: {},
                   additional_config: {},
                   node_mapping: node_mapping,
                   account: account,
                   workflow: workflow)

      allow(WorkflowBlueprint).to receive(:render_as_hash)
        .with(loop_workflow, view: :config_export)
        .and_return({ id: 123, name: 'Test Loop Workflow' })

      json = WorkflowNodesBlueprint.render_as_hash(obj, { view: :config_export, root: nil })

      expect(json[:loop_block]).to be_present
    end

    it 'covers loop_block field when reader_node is nil' do
      stub_const('Workflow::WORKFLOW_CONSTANTS', { subflow: [], loop_block: [90002] })

      loop_workflow = double('LoopWorkflow', id: 123, name: 'Test Loop Workflow')
      allow(loop_workflow).to receive(:name=)
      account = double('Account', workflows: double('Workflows'))
      allow(account.workflows).to receive(:find_by).with(id: 7).and_return(loop_workflow)

      # Set up subflow_defs with loop_data for reader parent_type
      subflow_def = double('SubflowDef', loop_data: {
        parent_type: 'reader',
        evaluate_on: 1
      })
      allow(subflow_def).to receive(:[]).with(:loop_data).and_return({
        parent_type: 'reader',
        evaluate_on: 1
      })
      allow(workflow).to receive(:subflow_defs).and_return([subflow_def])

      # Mock nodes.find_by to return nil (reader_node not found)
      allow(workflow).to receive(:nodes).and_return(double(find_by: nil))

      obj = double('WorkflowNode',
                   label: 'Loop Node',
                   wf_node: 90002,
                   data: {},
                   additional_config: {},
                   node_mapping: node_mapping,
                   account: account,
                   workflow: workflow)

      allow(WorkflowBlueprint).to receive(:render_as_hash)
        .with(loop_workflow, view: :config_export)
        .and_return({ id: 123, name: 'Test Loop Workflow' })

      json = WorkflowNodesBlueprint.render_as_hash(obj, { view: :config_export, root: nil })

      expect(json[:loop_block]).to be_present
    end

    it 'covers loop_block field when loop_evaluate_on_co_type is present' do
      stub_const('Workflow::WORKFLOW_CONSTANTS', { subflow: [], loop_block: [90002] })

      loop_workflow = double('LoopWorkflow', id: 123, name: 'Test Loop Workflow')
      allow(loop_workflow).to receive(:name=)
      account = double('Account', workflows: double('Workflows'))
      allow(account.workflows).to receive(:find_by).with(id: 7).and_return(loop_workflow)

      # Set up subflow_defs with loop_data for reader parent_type
      subflow_def = double('SubflowDef', loop_data: {
        parent_type: 'reader',
        evaluate_on: 1
      })
      allow(subflow_def).to receive(:[]).with(:loop_data).and_return({
        parent_type: 'reader',
        evaluate_on: 1
      })
      allow(workflow).to receive(:subflow_defs).and_return([subflow_def])

      # Mock nodes.find_by to return a reader node
      reader_node = double('ReaderNode',
                          id: 456,
                          data: {
                            evaluate_type: 'custom_objects',
                            evaluate_on: 123
                          })
      allow(workflow).to receive(:nodes).and_return(double(find_by: reader_node))

      # Mock business_objects.find_by
      business_object = double('BusinessObject', api_name: 'test_api')
      allow(Itil::BusinessObject).to receive(:find_by).with(id: 123).and_return(business_object)

      obj = double('WorkflowNode',
                   label: 'Loop Node',
                   wf_node: 90002,
                   data: {},
                   additional_config: {},
                   node_mapping: node_mapping,
                   account: account,
                   workflow: workflow)

      allow(WorkflowBlueprint).to receive(:render_as_hash)
        .with(loop_workflow, view: :config_export)
        .and_return({ id: 123, name: 'Test Loop Workflow' })

      json = WorkflowNodesBlueprint.render_as_hash(obj, { view: :config_export, root: nil })

      expect(json[:loop_block]).to be_present
      expect(json[:loop_block][:id]).to eq(123)
    end

    it 'covers loop_block field when business_objects.find_by returns nil' do
      stub_const('Workflow::WORKFLOW_CONSTANTS', { subflow: [], loop_block: [90002] })

      loop_workflow = double('LoopWorkflow', id: 123, name: 'Test Loop Workflow')
      allow(loop_workflow).to receive(:name=)
      account = double('Account', workflows: double('Workflows'))
      allow(account.workflows).to receive(:find_by).with(id: 7).and_return(loop_workflow)

      # Set up subflow_defs with loop_data for reader parent_type
      subflow_def = double('SubflowDef', loop_data: {
        parent_type: 'reader',
        evaluate_on: 1
      })
      allow(subflow_def).to receive(:[]).with(:loop_data).and_return({
        parent_type: 'reader',
        evaluate_on: 1
      })
      allow(workflow).to receive(:subflow_defs).and_return([subflow_def])

      # Mock nodes.find_by to return a reader node
      reader_node = double('ReaderNode',
                          id: 456,
                          data: {
                            evaluate_type: 'custom_objects',
                            evaluate_on: 123
                          })
      allow(workflow).to receive(:nodes).and_return(double(find_by: reader_node))

      # Mock business_objects.find_by to return nil (line 38 coverage)
      allow(Itil::BusinessObject).to receive(:find_by).with(id: 123).and_return(nil)

      obj = double('WorkflowNode',
                   label: 'Loop Node',
                   wf_node: 90002,
                   data: {},
                   additional_config: {},
                   node_mapping: node_mapping,
                   account: account,
                   workflow: workflow)

      allow(WorkflowBlueprint).to receive(:render_as_hash)
        .with(loop_workflow, view: :config_export)
        .and_return({ id: 123, name: 'Test Loop Workflow' })

      json = WorkflowNodesBlueprint.render_as_hash(obj, { view: :config_export, root: nil })

      expect(json[:loop_block]).to be_present
      expect(json[:loop_block][:id]).to eq(123)
    end

    it 'covers loop_block field when loop_workflow is nil for logger coverage', testID: 'FR-XXXX' do
      stub_const('Workflow::WORKFLOW_CONSTANTS', { subflow: [], loop_block: [90002] })

      account = double('Account', workflows: double('Workflows'))
      # Mock find_by to return nil (loop_workflow not found) - covers loop_workflow&.id else branch
      allow(account.workflows).to receive(:find_by).with(id: 7).and_return(nil)

      # Set up subflow_defs with loop_data
      subflow_def = double('SubflowDef', loop_data: {
        parent_type: 'ticket',
        name: 'test_field'
      })
      allow(subflow_def).to receive(:[]).with(:loop_data).and_return({
        parent_type: 'ticket',
        name: 'test_field'
      })
      allow(workflow).to receive(:subflow_defs).and_return([subflow_def])

      obj = double('WorkflowNode',
                   label: 'Loop Node',
                   wf_node: 90002,
                   data: {},
                   additional_config: {},
                   node_mapping: node_mapping,
                   account: account,
                   workflow: workflow)

      # This will raise an error when trying to access loop_workflow.id, but the logger line should be hit first
      expect { WorkflowNodesBlueprint.render_as_hash(obj, { view: :config_export, root: nil }) }.to raise_error(NoMethodError)
    end

    it 'covers loop_block field when reader_node is nil for logger coverage', testID: 'FR-XXXX' do
      stub_const('Workflow::WORKFLOW_CONSTANTS', { subflow: [], loop_block: [90002] })

      loop_workflow = double('LoopWorkflow', id: 123, name: 'Test Loop Workflow')
      allow(loop_workflow).to receive(:name=)
      account = double('Account', workflows: double('Workflows'))
      allow(account.workflows).to receive(:find_by).with(id: 7).and_return(loop_workflow)

      # Set up subflow_defs with loop_data for reader parent_type
      subflow_def = double('SubflowDef', loop_data: {
        parent_type: 'reader',
        evaluate_on: 1
      })
      allow(subflow_def).to receive(:[]).with(:loop_data).and_return({
        parent_type: 'reader',
        evaluate_on: 1
      })
      allow(workflow).to receive(:subflow_defs).and_return([subflow_def])

      # Mock nodes.find_by to return nil (reader_node not found) - covers reader_node&.id else branch
      allow(workflow).to receive(:nodes).and_return(double(find_by: nil))

      obj = double('WorkflowNode',
                   label: 'Loop Node',
                   wf_node: 90002,
                   data: {},
                   additional_config: {},
                   node_mapping: node_mapping,
                   account: account,
                   workflow: workflow)

      allow(WorkflowBlueprint).to receive(:render_as_hash)
        .with(loop_workflow, view: :config_export)
        .and_return({ id: 123, name: 'Test Loop Workflow' })

      json = WorkflowNodesBlueprint.render_as_hash(obj, { view: :config_export, root: nil })

      expect(json[:loop_block]).to be_present
    end
  end
end
