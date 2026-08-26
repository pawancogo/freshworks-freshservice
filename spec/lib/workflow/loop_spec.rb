# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Workflow::Loop, type: :unit do
  let(:workflow_base) { double('workflow_base') }
  let(:loop_instance) { described_class.new(workflow_base) }
  let(:subflow_defs) { double('subflow_defs') }
  let(:events) { double('events') }

  before do
    stub_const('Workflow::SubflowDef::TYPES', {
      for_loop: 11002,
      do_while_loop: 11003,
      subflow: 11001
    })
    stub_const('Workflow::Constants::LOOP_BLOCK_TYPE', 'loop_block')

    allow(workflow_base).to receive(:subflow_defs).and_return(subflow_defs)
    allow(workflow_base).to receive(:events).and_return(events)
  end

  describe '#type' do
    it 'returns the loop block type constant' do
      expect(loop_instance.type).to eq('loop_block')
    end
  end

  describe '#loop_block?' do
    it 'always returns true' do
      expect(loop_instance.loop_block?).to be true
    end
  end

  describe '#for_loop?' do
    context 'when for_loop block exists' do
      before do
        allow(subflow_defs).to receive(:find_by).with(wf_node: 11002).and_return(double('for_loop', present?: true))
      end

      it 'returns true' do
        expect(loop_instance.for_loop?).to be true
      end
    end

    context 'when for_loop block does not exist' do
      before do
        allow(subflow_defs).to receive(:find_by).with(wf_node: 11002).and_return(nil)
      end

      it 'returns false' do
        expect(loop_instance.for_loop?).to be false
      end
    end
  end

  describe '#do_while_loop?' do
    context 'when do_while_loop block exists' do
      before do
        allow(subflow_defs).to receive(:find_by).with(wf_node: 11003).and_return(double('do_while_loop', present?: true))
      end

      it 'returns true' do
        expect(loop_instance.do_while_loop?).to be true
      end
    end

    context 'when do_while_loop block does not exist' do
      before do
        allow(subflow_defs).to receive(:find_by).with(wf_node: 11003).and_return(nil)
      end

      it 'returns false' do
        expect(loop_instance.do_while_loop?).to be false
      end
    end
  end

  describe '#build_block' do
    let(:built_subflow) { double('built_subflow') }
    let(:built_event) { double('built_event') }

    context 'when args include a for_loop node type' do
      let(:args) { { "wf_node" => 11002, "name" => "test loop" } }

      it 'builds a subflow_def' do
        expect(subflow_defs).to receive(:build).with(args).and_return(built_subflow)
        expect(loop_instance.build_block(args)).to eq(built_subflow)
      end
    end

    context 'when args include a do_while_loop node type' do
      let(:args) { { "wf_node" => 11003, "name" => "test loop" } }

      it 'builds a subflow_def' do
        expect(subflow_defs).to receive(:build).with(args).and_return(built_subflow)
        expect(loop_instance.build_block(args)).to eq(built_subflow)
      end
    end

    context 'when args do not include a loop type' do
      let(:args) { { "wf_node" => 11001, "name" => "test event" } }

      it 'builds an event' do
        expect(events).to receive(:build).with(args).and_return(built_event)
        expect(loop_instance.build_block(args)).to eq(built_event)
      end
    end
  end

  describe '#find_block' do
    let(:for_loop_block) { double('for_loop_block') }
    let(:do_while_loop_block) { double('do_while_loop_block') }
    let(:event_block) { double('event_block') }

    context 'when stage_id is a for_loop type' do
      it 'finds the subflow_def with the for_loop stage_id' do
        expect(subflow_defs).to receive(:find_by).with(wf_node: 11002).and_return(for_loop_block)
        expect(loop_instance.find_block(11002)).to eq(for_loop_block)
      end
    end

    context 'when stage_id is a do_while_loop type' do
      it 'finds the subflow_def with the do_while_loop stage_id' do
        expect(subflow_defs).to receive(:find_by).with(wf_node: 11003).and_return(do_while_loop_block)
        expect(loop_instance.find_block(11003)).to eq(do_while_loop_block)
      end
    end

    context 'when stage_id is not a loop type' do
      it 'finds the event with the given stage_id' do
        expect(events).to receive(:find_by).with(wf_node: 11001).and_return(event_block)
        expect(loop_instance.find_block(11001)).to eq(event_block)
      end
    end

    context 'when stage_id is a string' do
      it 'converts the stage_id to integer before checking' do
        expect(subflow_defs).to receive(:find_by).with(wf_node: '11002').and_return(for_loop_block)
        expect(loop_instance.find_block('11002')).to eq(for_loop_block)
      end
    end
  end
end
