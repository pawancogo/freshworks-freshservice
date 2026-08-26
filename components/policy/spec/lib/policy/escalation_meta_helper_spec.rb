# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Policy::EscalationMetaHelper, type: :model do
  let(:base_meta) { { requester_id: nil, responder_id: nil, group_ids: nil } }
  let(:alpha_agent) { double('Agent', user_id: 10, name: 'Agent Alpha') }
  let(:beta_agent) { double('Agent', user_id: 20, name: 'Agent Beta') }
  let(:support_group) { double('Group', id: 100, name: 'Support Team') }
  let(:ops_group) { double('Group', id: 200, name: 'Ops Team') }
  let(:account) { double('Account', id: 2, agents_from_cache: [alpha_agent, beta_agent], groups_from_cache: [support_group, ops_group]) }

  let(:base_class) do
    Class.new do
      attr_accessor :item, :base_meta, :account_ref

      def load_meta_data
        base_meta.dup
      end

      def current_account
        account_ref
      end
    end
  end

  let(:helper_class) do
    klass = Class.new(base_class) do
      include ::Policy::EscalationMetaHelper
      public :load_meta_data, :collect_escalation_ids, :merge_escalation_agents, :merge_escalation_groups
    end
    klass
  end

  def build_helper(escalations, meta: base_meta)
    item_dbl = double('XlaPolicy', id: 1)
    if escalations == :no_escalations
      allow(item_dbl).to receive(:respond_to?).with(:escalations).and_return(false)
    else
      allow(item_dbl).to receive(:respond_to?).with(:escalations).and_return(true)
      allow(item_dbl).to receive(:escalations).and_return(escalations)
    end

    obj = helper_class.new
    obj.item = item_dbl
    obj.base_meta = meta
    obj.account_ref = account
    obj
  end

  describe '#load_meta_data' do
    context 'when item does not respond to escalations' do
      it 'returns base meta unchanged' do
        result = build_helper(:no_escalations).load_meta_data

        expect(result[:responder_id]).to be_nil
        expect(result[:group_ids]).to be_nil
      end
    end

    context 'when escalations is empty' do
      it 'returns base meta unchanged' do
        result = build_helper({}).load_meta_data

        expect(result[:responder_id]).to be_nil
        expect(result[:group_ids]).to be_nil
      end
    end

    context 'when escalations have only agents_id with real IDs' do
      it 'merges resolved agents into responder_id' do
        escalations = {
          '1' => { 'agents_id' => [10], 'ag_list' => [] },
          '2' => { 'agents_id' => [20], 'ag_list' => [] }
        }
        result = build_helper(escalations).load_meta_data

        expect(result[:responder_id]).to eq({ 10 => 'Agent Alpha', 20 => 'Agent Beta' })
        expect(result[:group_ids]).to be_nil
      end
    end

    context 'when escalations have only ag_list with real IDs' do
      it 'merges resolved groups into group_ids' do
        escalations = {
          '1' => { 'agents_id' => [], 'ag_list' => [100] },
          '2' => { 'agents_id' => [], 'ag_list' => [200] }
        }
        result = build_helper(escalations).load_meta_data

        expect(result[:group_ids]).to eq({ 100 => 'Support Team', 200 => 'Ops Team' })
        expect(result[:responder_id]).to be_nil
      end
    end

    context 'when escalations have both agents_id and ag_list' do
      it 'merges both agents and groups into meta' do
        escalations = {
          '1' => { 'agents_id' => [10], 'ag_list' => [100] },
          '2' => { 'agents_id' => [20], 'ag_list' => [200] }
        }
        result = build_helper(escalations).load_meta_data

        expect(result[:responder_id]).to eq({ 10 => 'Agent Alpha', 20 => 'Agent Beta' })
        expect(result[:group_ids]).to eq({ 100 => 'Support Team', 200 => 'Ops Team' })
      end
    end

    context 'when agents_id contains only sentinel values (0, -1)' do
      it 'does not add responder_id to meta' do
        escalations = {
          '1' => { 'agents_id' => [0], 'ag_list' => [100] },
          '2' => { 'agents_id' => [-1], 'ag_list' => [] }
        }
        result = build_helper(escalations).load_meta_data

        expect(result[:responder_id]).to be_nil
        expect(result[:group_ids]).to eq({ 100 => 'Support Team' })
      end
    end

    context 'when agents_id has mix of sentinels and real IDs' do
      it 'filters sentinels and resolves only real agents' do
        escalations = {
          '1' => { 'agents_id' => [0], 'ag_list' => [] },
          '2' => { 'agents_id' => [-1], 'ag_list' => [] },
          '3' => { 'agents_id' => [10], 'ag_list' => [] }
        }
        result = build_helper(escalations).load_meta_data

        expect(result[:responder_id]).to eq({ 10 => 'Agent Alpha' })
      end
    end

    context 'when duplicate IDs exist across escalation levels' do
      it 'deduplicates agent and group IDs' do
        escalations = {
          '1' => { 'agents_id' => [10], 'ag_list' => [100] },
          '2' => { 'agents_id' => [10], 'ag_list' => [100] },
          '3' => { 'agents_id' => [20], 'ag_list' => [100] }
        }
        result = build_helper(escalations).load_meta_data

        expect(result[:responder_id]).to eq({ 10 => 'Agent Alpha', 20 => 'Agent Beta' })
        expect(result[:group_ids]).to eq({ 100 => 'Support Team' })
      end
    end

    context 'when base meta already has responder_id' do
      it 'merges escalation agents with existing responder_id' do
        existing_meta = { responder_id: { 99 => 'Existing Agent' }, group_ids: nil }
        escalations = { '1' => { 'agents_id' => [10], 'ag_list' => [] } }
        result = build_helper(escalations, meta: existing_meta).load_meta_data

        expect(result[:responder_id]).to eq({ 99 => 'Existing Agent', 10 => 'Agent Alpha' })
      end
    end

    context 'when base meta already has group_ids' do
      it 'merges escalation groups with existing group_ids' do
        existing_meta = { responder_id: nil, group_ids: { 999 => 'Existing Group' } }
        escalations = { '1' => { 'agents_id' => [], 'ag_list' => [100] } }
        result = build_helper(escalations, meta: existing_meta).load_meta_data

        expect(result[:group_ids]).to eq({ 999 => 'Existing Group', 100 => 'Support Team' })
      end
    end

    context 'when escalation agent ID not found in cache' do
      it 'skips unresolvable agent IDs' do
        escalations = { '1' => { 'agents_id' => [999], 'ag_list' => [] } }
        result = build_helper(escalations).load_meta_data

        expect(result[:responder_id]).to eq({})
      end
    end

    context 'when escalation group ID not found in cache' do
      it 'skips unresolvable group IDs' do
        escalations = { '1' => { 'agents_id' => [], 'ag_list' => [999] } }
        result = build_helper(escalations).load_meta_data

        expect(result[:group_ids]).to eq({})
      end
    end
  end
end
