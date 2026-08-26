# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Workflow::EventWorkflow, type: :unit do
  let(:workflow_base) { double('workflow_base') }
  let(:events_relation) { double('events_relation') }
  let(:event_workflow) { described_class.new(workflow_base) }

  before do
    allow(workflow_base).to receive(:events).and_return(events_relation)
  end

  describe '#initialize' do
    it 'sets the workflow_base attribute' do
      expect(event_workflow.workflow_base).to eq(workflow_base)
    end
  end

  describe '#flows' do
    let(:flow_values) { %w[flow1 flow2 flow3] }

    before do
      allow(events_relation).to receive(:pluck).with(:flow).and_return(flow_values)
    end

    it 'returns plucked flow values from workflow_base events' do
      expect(event_workflow.flows).to eq(flow_values)
    end

    it 'calls pluck with :flow on events relation' do
      event_workflow.flows
      expect(events_relation).to have_received(:pluck).with(:flow)
    end
  end

  describe '#blocks' do
    let(:events_with_nodes) { double('events_with_nodes') }

    before do
      allow(events_relation).to receive(:includes).with(:nodes).and_return(events_with_nodes)
    end

    it 'returns events with included nodes' do
      expect(event_workflow.blocks).to eq(events_with_nodes)
    end

    it 'calls includes with :nodes on events relation' do
      event_workflow.blocks
      expect(events_relation).to have_received(:includes).with(:nodes)
    end
  end

  describe '#build_block' do
    let(:args) { { name: 'test_event', wf_node: 'node_1' } }
    let(:built_event) { double('built_event') }

    before do
      allow(events_relation).to receive(:build).with(args).and_return(built_event)
    end

    it 'builds a new event with given arguments' do
      expect(event_workflow.build_block(args)).to eq(built_event)
    end

    it 'calls build on events relation with correct arguments' do
      event_workflow.build_block(args)
      expect(events_relation).to have_received(:build).with(args)
    end
  end

  describe '#get_blocks' do
    let(:event1) { double('event1', wf_node: 'node_1') }
    let(:event2) { double('event2', wf_node: 'node_2') }
    let(:event3) { double('event3', wf_node: 'node_1') }
    let(:events) { [event1, event2, event3] }
    let(:grouped_events) { { 'node_1' => [event1, event3], 'node_2' => [event2] } }

    before do
      allow(events_relation).to receive(:group_by).and_yield(event1).and_yield(event2).and_yield(event3).and_return(grouped_events)
    end

    it 'returns events grouped by wf_node' do
      expect(event_workflow.get_blocks).to eq(grouped_events)
    end

    it 'calls group_by with wf_node on events relation' do
      event_workflow.get_blocks
      expect(events_relation).to have_received(:group_by)
    end
  end

  describe '#find_block' do
    let(:stage_id) { 'stage_123' }
    let(:found_event) { double('found_event') }

    before do
      allow(events_relation).to receive(:find_by).with(wf_node: stage_id).and_return(found_event)
    end

    it 'finds event by wf_node' do
      expect(event_workflow.find_block(stage_id)).to eq(found_event)
    end

    it 'calls find_by with wf_node on events relation' do
      event_workflow.find_block(stage_id)
      expect(events_relation).to have_received(:find_by).with(wf_node: stage_id)
    end

    context 'when event is not found' do
      before do
        allow(events_relation).to receive(:find_by).with(wf_node: stage_id).and_return(nil)
      end

      it 'returns nil' do
        expect(event_workflow.find_block(stage_id)).to be_nil
      end
    end
  end

  describe '#type' do
    context 'when workflow_base is scheduled' do
      before do
        allow(workflow_base).to receive(:scheduled?).and_return(true)
      end

      it 'returns SCHEDULED_WF_TYPE constant' do
        expect(event_workflow.type).to eq(Workflow::Constants::SCHEDULED_WF_TYPE)
      end
    end

    context 'when workflow_base is not scheduled' do
      before do
        allow(workflow_base).to receive(:scheduled?).and_return(false)
      end

      it 'returns EVENT_BASED_WF_TYPE constant' do
        expect(event_workflow.type).to eq(Workflow::Constants::EVENT_BASED_WF_TYPE)
      end
    end
  end

  describe '#subflow?' do
    it 'always returns false' do
      expect(event_workflow.subflow?).to eq(false)
    end
  end

  describe '#loop_block?' do
    it 'always returns false' do
      expect(event_workflow.loop_block?).to eq(false)
    end
  end

  # Integration specs to test method interactions
  describe 'integration scenarios' do
    let(:mock_events) do
      [
        double('event1', wf_node: 'node_1'),
        double('event2', wf_node: 'node_2'),
        double('event3', wf_node: 'node_1')
      ]
    end

    before do
      allow(events_relation).to receive(:pluck).with(:flow).and_return(%w[flow1 flow2])
      allow(events_relation).to receive(:includes).with(:nodes).and_return(mock_events)
      allow(events_relation).to receive(:group_by).and_return({ 'node_1' => [mock_events[0], mock_events[2]], 'node_2' => [mock_events[1]] })
      allow(workflow_base).to receive(:scheduled?).and_return(false)
    end

    it 'can chain multiple operations correctly' do
      flows = event_workflow.flows
      blocks = event_workflow.blocks
      grouped_blocks = event_workflow.get_blocks
      type = event_workflow.type

      expect(flows).to eq(%w[flow1 flow2])
      expect(blocks).to eq(mock_events)
      expect(grouped_blocks).to have_key('node_1')
      expect(grouped_blocks).to have_key('node_2')
      expect(type).to eq(Workflow::Constants::EVENT_BASED_WF_TYPE)
    end
  end

  # Edge cases and error handling
  describe 'edge cases' do
    context 'when events relation is empty' do
      before do
        allow(events_relation).to receive(:pluck).with(:flow).and_return([])
        allow(events_relation).to receive(:includes).with(:nodes).and_return([])
        allow(events_relation).to receive(:group_by).and_return({})
      end

      it 'handles empty flows correctly' do
        expect(event_workflow.flows).to eq([])
      end

      it 'handles empty blocks correctly' do
        expect(event_workflow.blocks).to eq([])
      end

      it 'handles empty grouped blocks correctly' do
        expect(event_workflow.get_blocks).to eq({})
      end
    end

    context 'when workflow_base methods raise errors' do
      before do
        allow(workflow_base).to receive(:scheduled?).and_raise(StandardError.new('Database error'))
      end

      it 'propagates errors from workflow_base' do
        expect { event_workflow.type }.to raise_error(StandardError, 'Database error')
      end
    end
  end

  # Testing attr_reader
  describe 'attribute readers' do
    it 'provides read access to workflow_base' do
      expect(event_workflow).to respond_to(:workflow_base)
      expect(event_workflow.workflow_base).to eq(workflow_base)
    end

    it 'does not provide write access to workflow_base' do
      expect(event_workflow).not_to respond_to(:workflow_base=)
    end
  end
end
