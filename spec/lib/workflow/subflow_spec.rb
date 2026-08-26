# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Workflow::Subflow, type: :unit do
  let(:workflow_base) { double('workflow_base') }
  let(:subflow_defs_relation) { double('subflow_defs_relation') }
  let(:events_relation) { double('events_relation') }
  let(:subflow) { described_class.new(workflow_base) }

  before do
    allow(workflow_base).to receive(:subflow_defs).and_return(subflow_defs_relation)
    allow(workflow_base).to receive(:events).and_return(events_relation)
  end

  describe '#initialize' do
    it 'sets the workflow_base attribute' do
      expect(subflow.workflow_base).to eq(workflow_base)
    end
  end

  describe '#flows' do
    let(:subflow_def_flows) { %w[subflow_flow1 subflow_flow2] }
    let(:event_flows) { %w[event_flow1 event_flow2] }
    let(:expected_flows) { %w[subflow_flow1 subflow_flow2 event_flow1 event_flow2] }

    before do
      allow(subflow_defs_relation).to receive(:pluck).with(:flow).and_return(subflow_def_flows)
      allow(events_relation).to receive(:pluck).with(:flow).and_return(event_flows)
    end

    it 'returns combined flows from both subflow_defs and events' do
      expect(subflow.flows).to eq(expected_flows)
    end

    it 'calls pluck with :flow on both subflow_defs and events relations' do
      subflow.flows
      expect(subflow_defs_relation).to have_received(:pluck).with(:flow)
      expect(events_relation).to have_received(:pluck).with(:flow)
    end

    context 'when subflow_defs has empty flows' do
      before do
        allow(subflow_defs_relation).to receive(:pluck).with(:flow).and_return([])
      end

      it 'returns only event flows' do
        expect(subflow.flows).to eq(event_flows)
      end
    end

    context 'when events has empty flows' do
      before do
        allow(events_relation).to receive(:pluck).with(:flow).and_return([])
      end

      it 'returns only subflow_def flows' do
        expect(subflow.flows).to eq(subflow_def_flows)
      end
    end

    context 'when both relations have empty flows' do
      before do
        allow(subflow_defs_relation).to receive(:pluck).with(:flow).and_return([])
        allow(events_relation).to receive(:pluck).with(:flow).and_return([])
      end

      it 'returns empty array' do
        expect(subflow.flows).to eq([])
      end
    end
  end

  describe '#blocks' do
    let(:subflow_def1) { double('subflow_def1') }
    let(:subflow_def2) { double('subflow_def2') }
    let(:event1) { double('event1') }
    let(:event2) { double('event2') }
    let(:subflow_defs_with_nodes) { [subflow_def1, subflow_def2] }
    let(:events_with_nodes) { [event1, event2] }
    let(:expected_blocks) { [subflow_def1, subflow_def2, event1, event2] }

    before do
      allow(subflow_defs_relation).to receive(:includes).with(:nodes).and_return(subflow_defs_with_nodes)
      allow(events_relation).to receive(:includes).with(:nodes).and_return(events_with_nodes)
    end

    it 'returns flattened combined blocks from both subflow_defs and events with included nodes' do
      expect(subflow.blocks).to eq(expected_blocks)
    end

    it 'calls includes with :nodes on both subflow_defs and events relations' do
      subflow.blocks
      expect(subflow_defs_relation).to have_received(:includes).with(:nodes)
      expect(events_relation).to have_received(:includes).with(:nodes)
    end
  end

  describe '#build_block' do
    let(:args) { { 'name' => 'test_block', 'wf_node' => wf_node } }
    let(:built_subflow_def) { double('built_subflow_def') }
    let(:built_event) { double('built_event') }

    before do
      allow(subflow_defs_relation).to receive(:build).with(args).and_return(built_subflow_def)
      allow(events_relation).to receive(:build).with(args).and_return(built_event)
    end

    context 'when wf_node string cannot be included in integer range (actual behavior)' do
      let(:wf_node) { '11001' }

      before do
        stub_const('Workflow::SubflowDef::TYPES', { subflow: 11001 })
      end

      it 'builds an event (not subflow_def) because string check against integer value fails' do
        expect(subflow.build_block(args)).to eq(built_event)
      end

      it 'calls build on events relation due to failed string-to-integer value check' do
        subflow.build_block(args)
        expect(events_relation).to have_received(:build).with(args)
        expect(subflow_defs_relation).not_to have_received(:build)
      end
    end

    context 'when wf_node is not equal to Workflow::SubflowDef::TYPES[:subflow]' do
      let(:wf_node) { '2001' }

      before do
        stub_const('Workflow::SubflowDef::TYPES', { subflow: 11001 })
      end

      it 'builds an event with given arguments' do
        expect(subflow.build_block(args)).to eq(built_event)
      end

      it 'calls build on events relation with correct arguments' do
        subflow.build_block(args)
        expect(events_relation).to have_received(:build).with(args)
        expect(subflow_defs_relation).not_to have_received(:build)
      end
    end

    context 'when wf_node is nil' do
      let(:wf_node) { nil }

      before do
        stub_const('Workflow::SubflowDef::TYPES', { subflow: 11001 })
      end

      it 'builds an event with given arguments' do
        expect(subflow.build_block(args)).to eq(built_event)
      end

      it 'calls build on events relation' do
        subflow.build_block(args)
        expect(events_relation).to have_received(:build).with(args)
        expect(subflow_defs_relation).not_to have_received(:build)
      end
    end

    context 'when wf_node is an integer that matches the TYPES[:subflow] value' do
      let(:args) { { 'name' => 'test_block', 'wf_node' => 11001 } }

      before do
        stub_const('Workflow::SubflowDef::TYPES', { subflow: 11001 })
      end

      it 'builds a subflow_def when integer wf_node matches TYPES[:subflow]' do
        expect(subflow.build_block(args)).to eq(built_subflow_def)
      end

      it 'calls build on subflow_defs relation with integer wf_node' do
        subflow.build_block(args)
        expect(subflow_defs_relation).to have_received(:build).with(args)
        expect(events_relation).not_to have_received(:build)
      end
    end
  end

  describe '#get_blocks' do
    let(:subflow_def1) { double('subflow_def1', wf_node: 'node_1') }
    let(:subflow_def2) { double('subflow_def2', wf_node: 'node_2') }
    let(:event1) { double('event1', wf_node: 'node_1') }
    let(:event2) { double('event2', wf_node: 'node_3') }
    let(:grouped_subflow_defs) { { 'node_1' => [subflow_def1], 'node_2' => [subflow_def2] } }
    let(:grouped_events) { { 'node_1' => [event1], 'node_3' => [event2] } }
    let(:expected_merged_groups) { { 'node_1' => [event1], 'node_2' => [subflow_def2], 'node_3' => [event2] } }

    before do
      allow(subflow_defs_relation).to receive(:group_by).and_return(grouped_subflow_defs)
      allow(events_relation).to receive(:group_by).and_return(grouped_events)
    end

    it 'returns merged groups from both subflow_defs and events (events override subflow_defs for same keys)' do
      expect(subflow.get_blocks).to eq(expected_merged_groups)
    end

    it 'calls group_by on both subflow_defs and events relations' do
      subflow.get_blocks
      expect(subflow_defs_relation).to have_received(:group_by)
      expect(events_relation).to have_received(:group_by)
    end

    context 'when there are no overlapping keys' do
      let(:grouped_subflow_defs) { { 'node_1' => [subflow_def1], 'node_2' => [subflow_def2] } }
      let(:grouped_events) { { 'node_3' => [event2], 'node_4' => [event1] } }
      let(:expected_merged_groups) { { 'node_1' => [subflow_def1], 'node_2' => [subflow_def2], 'node_3' => [event2], 'node_4' => [event1] } }

      it 'returns all groups combined' do
        expect(subflow.get_blocks).to eq(expected_merged_groups)
      end
    end

    context 'when subflow_defs grouping is empty' do
      before do
        allow(subflow_defs_relation).to receive(:group_by).and_return({})
      end

      it 'returns only events grouping' do
        expect(subflow.get_blocks).to eq(grouped_events)
      end
    end

    context 'when events grouping is empty' do
      before do
        allow(events_relation).to receive(:group_by).and_return({})
      end

      it 'returns only subflow_defs grouping' do
        expect(subflow.get_blocks).to eq(grouped_subflow_defs)
      end
    end
  end

  describe '#find_block' do
    let(:found_subflow_def) { double('found_subflow_def') }
    let(:found_event) { double('found_event') }

    before do
      allow(subflow_defs_relation).to receive(:find_by).with(wf_node: stage_id).and_return(found_subflow_def)
      allow(events_relation).to receive(:find_by).with(wf_node: stage_id).and_return(found_event)
    end

    context 'when stage_id matches Workflow::SubflowDef::TYPES[:subflow]' do
      let(:stage_id) { 11001 }

      before do
        stub_const('Workflow::SubflowDef::TYPES', { subflow: 11001 })
      end

      it 'finds subflow_def by wf_node' do
        expect(subflow.find_block(stage_id)).to eq(found_subflow_def)
      end

      it 'calls find_by with wf_node on subflow_defs relation' do
        subflow.find_block(stage_id)
        expect(subflow_defs_relation).to have_received(:find_by).with(wf_node: stage_id)
        expect(events_relation).not_to have_received(:find_by)
      end

      context 'when subflow_def is not found' do
        before do
          allow(subflow_defs_relation).to receive(:find_by).with(wf_node: stage_id).and_return(nil)
        end

        it 'returns nil' do
          expect(subflow.find_block(stage_id)).to be_nil
        end
      end
    end

    context 'when stage_id does not match Workflow::SubflowDef::TYPES[:subflow]' do
      let(:stage_id) { 2001 }

      before do
        stub_const('Workflow::SubflowDef::TYPES', { subflow: 11001 })
      end

      it 'finds event by wf_node' do
        expect(subflow.find_block(stage_id)).to eq(found_event)
      end

      it 'calls find_by with wf_node on events relation' do
        subflow.find_block(stage_id)
        expect(events_relation).to have_received(:find_by).with(wf_node: stage_id)
        expect(subflow_defs_relation).not_to have_received(:find_by)
      end

      context 'when event is not found' do
        before do
          allow(events_relation).to receive(:find_by).with(wf_node: stage_id).and_return(nil)
        end

        it 'returns nil' do
          expect(subflow.find_block(stage_id)).to be_nil
        end
      end
    end

    context 'when stage_id is a string representing a subflow_def node' do
      let(:stage_id) { '11001' }

      before do
        stub_const('Workflow::SubflowDef::TYPES', { subflow: 11001 })
      end

      it 'converts stage_id to integer and finds subflow_def' do
        expect(subflow.find_block(stage_id)).to eq(found_subflow_def)
      end

      it 'calls find_by with wf_node on subflow_defs relation' do
        subflow.find_block(stage_id)
        expect(subflow_defs_relation).to have_received(:find_by).with(wf_node: stage_id)
        expect(events_relation).not_to have_received(:find_by)
      end
    end
  end

  describe '#type' do
    it 'returns SUBFLOW_TYPE constant' do
      expect(subflow.type).to eq(Workflow::Constants::SUBFLOW_TYPE)
    end

    it 'returns the same value consistently' do
      first_call = subflow.type
      second_call = subflow.type
      expect(first_call).to eq(second_call)
      expect(first_call).to eq(Workflow::Constants::SUBFLOW_TYPE)
    end
  end

  describe '#subflow?' do
    it 'always returns true' do
      expect(subflow.subflow?).to eq(true)
    end

    it 'returns true consistently' do
      expect(subflow.subflow?).to eq(true)
      expect(subflow.subflow?).to eq(true)
    end
  end

  describe '#loop_block?' do
    it 'always returns false' do
      expect(subflow.loop_block?).to eq(false)
    end

    it 'does not depend on workflow_base.loop_block?' do
      allow(workflow_base).to receive(:loop_block?).and_return(true)
      expect(subflow.loop_block?).to eq(false)
    end
  end

  # Integration specs to test method interactions
  describe 'integration scenarios' do
    let(:mock_subflow_defs) do
      [
        double('subflow_def1', wf_node: 11001),
        double('subflow_def2', wf_node: 11001)
      ]
    end
    let(:mock_events) do
      [
        double('event1', wf_node: 2001),
        double('event2', wf_node: 2002)
      ]
    end

    before do
      stub_const('Workflow::SubflowDef::TYPES', { subflow: 11001 })
      allow(subflow_defs_relation).to receive(:pluck).with(:flow).and_return(['subflow_flow1'])
      allow(events_relation).to receive(:pluck).with(:flow).and_return(['event_flow1'])
      allow(subflow_defs_relation).to receive(:includes).with(:nodes).and_return(mock_subflow_defs)
      allow(events_relation).to receive(:includes).with(:nodes).and_return(mock_events)
      allow(subflow_defs_relation).to receive(:group_by).and_return({ 11001 => mock_subflow_defs })
      allow(events_relation).to receive(:group_by).and_return({ 2001 => [mock_events[0]], 2002 => [mock_events[1]] })
    end

    it 'can chain multiple operations correctly' do
      flows = subflow.flows
      blocks = subflow.blocks
      grouped_blocks = subflow.get_blocks
      type = subflow.type
      is_subflow = subflow.subflow?

      expect(flows).to eq(%w[subflow_flow1 event_flow1])
      expect(blocks).to eq([mock_subflow_defs[0], mock_subflow_defs[1], mock_events[0], mock_events[1]])
      expect(grouped_blocks).to have_key(11001)
      expect(grouped_blocks).to have_key(2001)
      expect(grouped_blocks).to have_key(2002)
      expect(type).to eq(Workflow::Constants::SUBFLOW_TYPE)
      expect(is_subflow).to eq(true)
    end

    it 'can build and find blocks correctly' do
      subflow_def_args = { 'wf_node' => 11001, 'name' => 'test_subflow_def' }  # integer works for subflow_def
      event_args = { 'wf_node' => '2001', 'name' => 'test_event' }  # string always goes to events

      built_subflow_def = double('built_subflow_def')
      built_event = double('built_event')
      found_subflow_def = double('found_subflow_def')
      found_event = double('found_event')

      allow(subflow_defs_relation).to receive(:build).with(subflow_def_args).and_return(built_subflow_def)
      allow(events_relation).to receive(:build).with(event_args).and_return(built_event)
      allow(subflow_defs_relation).to receive(:find_by).with(wf_node: 11001).and_return(found_subflow_def)
      allow(events_relation).to receive(:find_by).with(wf_node: 2001).and_return(found_event)

      built_subflow_def_result = subflow.build_block(subflow_def_args)
      built_event_result = subflow.build_block(event_args)
      found_subflow_def_result = subflow.find_block(11001)
      found_event_result = subflow.find_block(2001)

      expect(built_subflow_def_result).to eq(built_subflow_def)
      expect(built_event_result).to eq(built_event)
      expect(found_subflow_def_result).to eq(found_subflow_def)
      expect(found_event_result).to eq(found_event)
    end
  end

  # Edge cases and error handling
  describe 'edge cases' do
    context 'when both relations are empty' do
      before do
        allow(subflow_defs_relation).to receive(:pluck).with(:flow).and_return([])
        allow(events_relation).to receive(:pluck).with(:flow).and_return([])
        allow(subflow_defs_relation).to receive(:includes).with(:nodes).and_return([])
        allow(events_relation).to receive(:includes).with(:nodes).and_return([])
        allow(subflow_defs_relation).to receive(:group_by).and_return({})
        allow(events_relation).to receive(:group_by).and_return({})
      end

      it 'handles empty flows correctly' do
        expect(subflow.flows).to eq([])
      end

      it 'handles empty blocks correctly' do
        expect(subflow.blocks).to eq([])
      end

      it 'handles empty grouped blocks correctly' do
        expect(subflow.get_blocks).to eq({})
      end
    end

    context 'when workflow_base relations raise errors' do
      before do
        allow(subflow_defs_relation).to receive(:pluck).and_raise(StandardError.new('Database error'))
      end

      it 'propagates errors from subflow_defs relation' do
        expect { subflow.flows }.to raise_error(StandardError, 'Database error')
      end
    end

    context 'when Workflow::SubflowDef::TYPES is nil' do
      before do
        stub_const('Workflow::SubflowDef::TYPES', nil)
      end

      it 'raises NoMethodError in build_block when trying to access [:subflow] on nil' do
        args = { 'wf_node' => 11001 }
        built_event = double('built_event')
        allow(events_relation).to receive(:build).with(args).and_return(built_event)
        expect { subflow.build_block(args) }.to raise_error(NoMethodError)
      end

      it 'raises NoMethodError in find_block when trying to access [:subflow] on nil' do
        stage_id = 11001
        found_event = double('found_event')
        allow(events_relation).to receive(:find_by).with(wf_node: stage_id).and_return(found_event)
        expect { subflow.find_block(stage_id) }.to raise_error(NoMethodError)
      end
    end

    context 'when wf_node values are edge cases' do
      before do
        stub_const('Workflow::SubflowDef::TYPES', { subflow: 11001 })
      end

      it 'handles zero wf_node in build_block' do
        args = { 'wf_node' => 0 }
        built_event = double('built_event')
        allow(events_relation).to receive(:build).with(args).and_return(built_event)

        expect(subflow.build_block(args)).to eq(built_event)
      end

      it 'handles negative wf_node in find_block' do
        stage_id = -1
        found_event = double('found_event')
        allow(events_relation).to receive(:find_by).with(wf_node: stage_id).and_return(found_event)

        expect(subflow.find_block(stage_id)).to eq(found_event)
      end

      it 'handles boundary values correctly' do
        boundary_args = { 'wf_node' => 11001 }  # integer value
        boundary_stage_id = 11001

        built_subflow_def = double('built_subflow_def')
        found_subflow_def = double('found_subflow_def')

        allow(subflow_defs_relation).to receive(:build).with(boundary_args).and_return(built_subflow_def)
        allow(subflow_defs_relation).to receive(:find_by).with(wf_node: boundary_stage_id).and_return(found_subflow_def)

        expect(subflow.build_block(boundary_args)).to eq(built_subflow_def)
        expect(subflow.find_block(boundary_stage_id)).to eq(found_subflow_def)
      end
    end
  end

  # Testing attr_reader
  describe 'attribute readers' do
    it 'provides read access to workflow_base' do
      expect(subflow).to respond_to(:workflow_base)
      expect(subflow.workflow_base).to eq(workflow_base)
    end

    it 'does not provide write access to workflow_base' do
      expect(subflow).not_to respond_to(:workflow_base=)
    end
  end

  # Performance considerations (optional)
  describe 'performance considerations' do
    it 'does not make unnecessary calls to workflow_base' do
      # Reset call counts
      allow(workflow_base).to receive(:subflow_defs).and_return(subflow_defs_relation)
      allow(workflow_base).to receive(:events).and_return(events_relation)

      # Each method should only call what it needs
      subflow.type
      expect(workflow_base).not_to have_received(:subflow_defs)
      expect(workflow_base).not_to have_received(:events)

      subflow.subflow?
      expect(workflow_base).not_to have_received(:subflow_defs)
      expect(workflow_base).not_to have_received(:events)
    end
  end
end
