# frozen_string_literal: true

require 'spec_helper'

describe Workflow::WorkflowValidator, type: :unit do
  include WorkflowsHelper

  let(:account) { Account.current }
  let(:workflow) { double('workflow', nodes: []) }
  let(:validator) { described_class.new(workflow) }

  before do
    allow(validator).to receive(:node_type).and_return(:action)
  end

  describe '#invalid_workflow?' do
    context 'when there are no cycles in the workflow' do
      it 'returns false for a valid workflow' do
        flow = { 1 => 2, 2 => 3, 3 => 4 }
        expect(validator.invalid_workflow?(flow, 1)).to be false
      end

      it 'returns false for a workflow with branching' do
        flow = { 1 => { 0 => 2, 1 => 3 }, 2 => 4, 3 => 4, 4 => 5 }
        expect(validator.invalid_workflow?(flow, 1)).to be false
      end
    end

    context 'when there are cycles in the workflow' do
      it 'returns false for a workflow with cycles (visited set prevents infinite recursion)' do
        flow = { 1 => 2, 2 => 3, 3 => 1 }
        expect(validator.invalid_workflow?(flow, 1)).to be false
      end
    end

    context 'when there are invalid node types' do
      it 'returns true when a reader node is a leaf node' do
        flow = { 1 => 2, 2 => 3 }
        allow(validator).to receive(:node_type).with(3).and_return(:reader)
        expect(validator.invalid_workflow?(flow, 1)).to be true
      end

      it 'returns true when a condition node is a leaf node' do
        flow = { 1 => 2, 2 => 3 }
        allow(validator).to receive(:node_type).with(3).and_return(:condition)
        expect(validator.invalid_workflow?(flow, 1)).to be true
      end

      it 'returns true when a parser node is a leaf node' do
        flow = { 1 => 2, 2 => 3 }
        allow(validator).to receive(:node_type).with(3).and_return(:parser)
        expect(validator.invalid_workflow?(flow, 1)).to be true
      end

      it 'returns true when an expression node is a leaf node' do
        flow = { 1 => 2, 2 => 3 }
        allow(validator).to receive(:node_type).with(3).and_return(:expression)
        expect(validator.invalid_workflow?(flow, 1)).to be true
      end
    end
  end

  describe '#valid?' do
    it 'calls fetch_event_workflow_loop_blocks' do
      expect(validator).to receive(:fetch_event_workflow_loop_blocks).and_return(true)
      expect(validator.valid?).to be true
    end
  end

  describe '#fetch_event_workflow_loop_blocks' do
    context 'when there are no nodes with mappings' do
      before do
        allow(validator).to receive(:nodes_with_mappings?).and_return(false)
      end

      it 'returns true' do
        expect(validator.fetch_event_workflow_loop_blocks).to be true
      end
    end

    context 'when there are nodes with mappings' do
      let(:loop_workflows) { [] }

      before do
        allow(validator).to receive(:nodes_with_mappings?).and_return(true)
        allow(validator).to receive(:find_loop_blocks_from_references).and_return(loop_workflows)
      end

      it 'calls validate_loop_blocks with the loop workflows' do
        expect(validator).to receive(:validate_loop_blocks).with(loop_workflows).and_return(true)
        expect(validator.fetch_event_workflow_loop_blocks).to be true
      end
    end
  end

  describe '#validate_loop_blocks' do
    context 'when loop_workflows is empty' do
      it 'returns true' do
        expect(validator.send(:validate_loop_blocks, [])).to be true
      end
    end

    context 'when loop_workflows has valid workflows' do
      let(:workflow) { double('workflow') }
      let(:composite_workflow) { double('composite_workflow') }
      let(:block) { double('block', flow: { 1 => 2, 2 => 3 }, wf_node: 1) }

      before do
        allow(::Workflow::ModuleFactory).to receive(:get_composite_workflow).with(workflow).and_return(composite_workflow)
        allow(composite_workflow).to receive(:blocks).and_return([block])
        allow(validator).to receive(:invalid_workflow?).with(block.flow, block.wf_node).and_return(false)
      end

      it 'returns true' do
        expect(validator.send(:validate_loop_blocks, [workflow])).to be true
      end
    end

    context 'when loop_workflows has invalid workflows' do
      context 'when flow is blank' do
        let(:workflow) { double('workflow') }
        let(:composite_workflow) { double('composite_workflow') }
        let(:block) { double('block', flow: nil, wf_node: 1) }

        before do
          allow(::Workflow::ModuleFactory).to receive(:get_composite_workflow).with(workflow).and_return(composite_workflow)
          allow(composite_workflow).to receive(:blocks).and_return([block])
        end

        it 'returns false' do
          expect(validator.send(:validate_loop_blocks, [workflow])).to be false
        end
      end

      context 'when invalid_workflow? returns true' do
        let(:workflow) { double('workflow') }
        let(:composite_workflow) { double('composite_workflow') }
        let(:block) { double('block', flow: { 1 => 2, 2 => 3 }, wf_node: 1) }

        before do
          allow(::Workflow::ModuleFactory).to receive(:get_composite_workflow).with(workflow).and_return(composite_workflow)
          allow(composite_workflow).to receive(:blocks).and_return([block])
          allow(validator).to receive(:invalid_workflow?).with(block.flow, block.wf_node).and_return(true)
        end

        it 'returns false' do
          expect(validator.send(:validate_loop_blocks, [workflow])).to be false
        end
      end
    end
  end

  describe '#nodes_with_mappings?' do
    it 'returns true when referenced_subflow_ids returns any ids' do
      allow(validator).to receive(:referenced_subflow_ids).and_return([1])
      expect(validator.send(:nodes_with_mappings?)).to be true
    end

    it 'returns false when referenced_subflow_ids returns no ids' do
      allow(validator).to receive(:referenced_subflow_ids).and_return([])
      expect(validator.send(:nodes_with_mappings?)).to be false
    end
  end

  describe '#referenced_subflow_ids' do
    let(:node_with_mapping) { double('node', node_mapping: double('node_mapping', subflow_id: 1)) }
    let(:node_without_mapping) { double('node', node_mapping: nil) }
    let(:nodes) { double('nodes') }

    context 'when there are nodes with mappings' do
      before do
        allow(workflow).to receive(:nodes).and_return(nodes)
        allow(nodes).to receive(:includes).with(:node_mapping).and_return([node_with_mapping, node_without_mapping])
      end

      it 'filters nodes with mappings and returns unique subflow ids' do
        expect(validator.send(:referenced_subflow_ids)).to eq([1])
      end

      it 'sets @referenced_workflows as a side effect' do
        validator.send(:referenced_subflow_ids)
        expect(validator.instance_variable_get(:@referenced_workflows)).to eq([1])
      end
    end

    context 'when there are no nodes with mappings' do
      before do
        allow(workflow).to receive(:nodes).and_return(nodes)
        allow(nodes).to receive(:includes).with(:node_mapping).and_return([node_without_mapping])
      end

      it 'returns empty array when no nodes have mappings' do
        expect(validator.send(:referenced_subflow_ids)).to eq([])
      end

      it 'sets @referenced_workflows to empty array as a side effect' do
        validator.send(:referenced_subflow_ids)
        expect(validator.instance_variable_get(:@referenced_workflows)).to eq([])
      end
    end
  end

  describe '#find_loop_blocks_from_references' do
    context 'when @referenced_workflows is empty' do
      before do
        validator.instance_variable_set(:@referenced_workflows, [])
      end

      it 'returns an empty array' do
        expect(validator.send(:find_loop_blocks_from_references)).to eq([])
      end
    end

    context 'when @referenced_workflows is not empty' do
      let(:relation) { double('ActiveRecord::Relation') }
      let(:workflow_record) { double('Workflow::WfBase') }

      before do
        validator.instance_variable_set(:@referenced_workflows, [1])
        stub_const('Workflow::TYPES', { loop_block: 1 })

        allow(Workflow::WfBase).to receive(:where).with(
          id: [1],
          workflow_type: 1
        ).and_return(relation)
      end

      it 'returns workflow records' do
        expect(validator.send(:find_loop_blocks_from_references)).to eq(relation)
      end
    end
  end
end
