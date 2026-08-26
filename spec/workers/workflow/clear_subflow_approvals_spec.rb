# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Workflow::ClearSubflowApprovals, type: :worker do
  setup :activate_authlogic
  include WorkflowsHelper
  include AccountHelper

  let_it_be(:workflow) do
    create_workflow(
      account_id: @account.id,
      name: 'Test Main Workflow',
      module_id: 1,
      workspace_id: Workspace.current.display_id
    )
  end

  let_it_be(:subflow_workflow) do
    create_workflow(
      account_id: @account.id,
      name: 'Test Subflow',
      module_id: 1,
      workspace_id: Workspace.current.display_id
    )
  end

  let(:worker) { described_class.new }
  let(:workflow_id) { workflow.id }
  let(:args) { { workflow_id: workflow_id } }

  before_all do
    @account.make_current
    ActsAsTenant.current_tenant = @account
  end

  before do
    # Mock Rails logger to avoid noise in test output
    allow(Rails.logger).to receive(:info)
    allow(Rails.logger).to receive(:error)
  end

  describe '#perform' do
    context 'Happy Scenario - workflow with subflow approval events' do
      let(:subflow_node) { double('SubflowNode', id: 12345) }
      let(:node_mapping) { double('NodeMapping', workflow: subflow_workflow) }
      let(:approval_event1) { double('ApprovalEvent', id: 1001, approval_event?: true) }
      let(:approval_event2) { double('ApprovalEvent', id: 1002, approval_event?: true) }
      let(:non_approval_event) { double('NonApprovalEvent', id: 1003, approval_event?: false) }

      before do
        # Setup workflow with subflow nodes
        allow(Account.current).to receive_message_chain(:workflows, :find_by).with(id: workflow_id).and_return(workflow)
        allow(workflow).to receive_message_chain(:nodes, :subflows, :includes).and_return([subflow_node])
        allow(subflow_node).to receive(:node_mapping).and_return(node_mapping)
        allow(subflow_workflow).to receive(:events).and_return([approval_event1, approval_event2, non_approval_event])

        # Mock the helper method
        allow(worker).to receive(:clear_wf_event_from_approval_sets)
      end

      it 'should process subflow approval dependencies and clear approval sets' do
        worker.perform(args)

        expected_params = {
          filter_attributes: {
            wf_event_id: [1001, 1002],
            additional_data: { workflow: { subflow_node_id: [12345] } }
          },
          values_to_update: { wf_event_id: nil, wf_jid: nil, additional_data: nil }
        }

        expect(worker).to have_received(:clear_wf_event_from_approval_sets).with(expected_params)
        expect(Rails.logger).to have_received(:info).with("Workflow::ClearSubflowApprovals Args - #{args.inspect}")
        expect(Rails.logger).to have_received(:info).with("Processing approval dependencies for workflow with id: #{workflow_id}")
        expect(Rails.logger).to have_received(:info).with("Clearing approvals for subflow <-> workflow with id: #{workflow_id}, subflow_node_ids: [12345], approval_event_ids: [1001, 1002]")
      end
    end

    context 'Happy Scenario - multiple subflows with mixed approval events' do
      let(:subflow_node1) { double('SubflowNode1', id: 11111) }
      let(:subflow_node2) { double('SubflowNode2', id: 22222) }
      let(:node_mapping1) { double('NodeMapping1', workflow: subflow_workflow) }
      let(:node_mapping2) { double('NodeMapping2', workflow: subflow_workflow) }
      let(:approval_event1) { double('ApprovalEvent1', id: 2001, approval_event?: true) }
      let(:approval_event2) { double('ApprovalEvent2', id: 2002, approval_event?: true) }

      before do
        allow(Account.current).to receive_message_chain(:workflows, :find_by).with(id: workflow_id).and_return(workflow)
        allow(workflow).to receive_message_chain(:nodes, :subflows, :includes).and_return([subflow_node1, subflow_node2])
        allow(subflow_node1).to receive(:node_mapping).and_return(node_mapping1)
        allow(subflow_node2).to receive(:node_mapping).and_return(node_mapping2)
        allow(subflow_workflow).to receive(:events).and_return([approval_event1, approval_event2])
        allow(worker).to receive(:clear_wf_event_from_approval_sets)
      end

      it 'should collect approval events from all subflows' do
        worker.perform(args)

        expected_params = {
          filter_attributes: {
            wf_event_id: [2001, 2002], # Events from both subflows
            additional_data: { workflow: { subflow_node_id: [11111, 22222] } }
          },
          values_to_update: { wf_event_id: nil, wf_jid: nil, additional_data: nil }
        }

        expect(worker).to have_received(:clear_wf_event_from_approval_sets).with(expected_params)
      end
    end

    context 'Edge Case - workflow not found' do
      before do
        allow(Account.current).to receive_message_chain(:workflows, :find_by).with(id: workflow_id).and_return(nil)
        allow(worker).to receive(:clear_wf_event_from_approval_sets)
      end

      it 'should return early without processing when workflow is nil' do
        worker.perform(args)

        expect(worker).not_to have_received(:clear_wf_event_from_approval_sets)
        expect(Rails.logger).to have_received(:info).with("Processing approval dependencies for workflow with id: #{workflow_id}")
      end
    end

    context 'Edge Case - no subflow nodes' do
      before do
        allow(Account.current).to receive_message_chain(:workflows, :find_by).with(id: workflow_id).and_return(workflow)
        allow(workflow).to receive_message_chain(:nodes, :subflows, :includes).and_return([])
        allow(worker).to receive(:clear_wf_event_from_approval_sets)
      end

      it 'should not call clear_wf_event_from_approval_sets when no subflows exist' do
        worker.perform(args)

        expect(worker).not_to have_received(:clear_wf_event_from_approval_sets)
      end
    end

    context 'Edge Case - subflow with nil node_mapping' do
      let(:subflow_node) { double('SubflowNode', id: 33333) }

      before do
        allow(Account.current).to receive_message_chain(:workflows, :find_by).with(id: workflow_id).and_return(workflow)
        allow(workflow).to receive_message_chain(:nodes, :subflows, :includes).and_return([subflow_node])
        allow(subflow_node).to receive(:node_mapping).and_return(nil)
        allow(worker).to receive(:clear_wf_event_from_approval_sets)
      end

      it 'should skip subflow nodes with nil node_mapping' do
        worker.perform(args)

        expect(worker).not_to have_received(:clear_wf_event_from_approval_sets)
      end
    end

    context 'Edge Case - subflow with nil workflow' do
      let(:subflow_node) { double('SubflowNode', id: 44444) }
      let(:node_mapping) { double('NodeMapping', workflow: nil) }

      before do
        allow(Account.current).to receive_message_chain(:workflows, :find_by).with(id: workflow_id).and_return(workflow)
        allow(workflow).to receive_message_chain(:nodes, :subflows, :includes).and_return([subflow_node])
        allow(subflow_node).to receive(:node_mapping).and_return(node_mapping)
        allow(worker).to receive(:clear_wf_event_from_approval_sets)
      end

      it 'should skip subflow nodes with nil workflow' do
        worker.perform(args)

        expect(worker).not_to have_received(:clear_wf_event_from_approval_sets)
      end
    end

    context 'Edge Case - subflow with no approval events' do
      let(:subflow_node) { double('SubflowNode', id: 55555) }
      let(:node_mapping) { double('NodeMapping', workflow: subflow_workflow) }
      let(:non_approval_event) { double('NonApprovalEvent', id: 3001, approval_event?: false) }

      before do
        allow(Account.current).to receive_message_chain(:workflows, :find_by).with(id: workflow_id).and_return(workflow)
        allow(workflow).to receive_message_chain(:nodes, :subflows, :includes).and_return([subflow_node])
        allow(subflow_node).to receive(:node_mapping).and_return(node_mapping)
        allow(subflow_workflow).to receive(:events).and_return([non_approval_event])
        allow(worker).to receive(:clear_wf_event_from_approval_sets)
      end

      it 'should not call clear_wf_event_from_approval_sets when no approval events exist' do
        worker.perform(args)

        expect(worker).not_to have_received(:clear_wf_event_from_approval_sets)
      end
    end

    context 'Edge Case - subflow with empty events' do
      let(:subflow_node) { double('SubflowNode', id: 66666) }
      let(:node_mapping) { double('NodeMapping', workflow: subflow_workflow) }

      before do
        allow(Account.current).to receive_message_chain(:workflows, :find_by).with(id: workflow_id).and_return(workflow)
        allow(workflow).to receive_message_chain(:nodes, :subflows, :includes).and_return([subflow_node])
        allow(subflow_node).to receive(:node_mapping).and_return(node_mapping)
        allow(subflow_workflow).to receive(:events).and_return([])
        allow(worker).to receive(:clear_wf_event_from_approval_sets)
      end

      it 'should not call clear_wf_event_from_approval_sets when events collection is empty' do
        worker.perform(args)

        expect(worker).not_to have_received(:clear_wf_event_from_approval_sets)
      end
    end
  end

  describe 'Sidekiq configuration' do
    it 'should be configured with correct queue' do
      expect(described_class.sidekiq_options_hash['queue']).to eq(:clear_subflow_approvals)
    end

    it 'should include Workflow::ApprovalSetsHelper' do
      expect(described_class.included_modules).to include(Workflow::ApprovalSetsHelper)
    end

    it 'should inherit from BaseWorker' do
      expect(described_class.superclass).to eq(BaseWorker)
    end
  end
end
