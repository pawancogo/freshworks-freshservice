# frozen_string_literal: true

# Mirrors +lib/escalation/helpers/group_agent_resolution.rb+ for coverage / Crystalball mapping.
require 'spec_helper'

RSpec.describe Escalation::Helpers::GroupAgentResolution, type: :unit do
  describe '.calculate_agents_for_xla_level' do
    let(:workspace) { instance_double(Workspace) }
    let(:entity) { double('entity', workspace: workspace) }

    after { Current.escalation_agent_group_list = nil }

    it 'returns [] when ag_list is not an Array' do
      expect(
        described_class.calculate_agents_for_xla_level({ ag_list: 'nope' }, entity: entity, escalation_config: {})
      ).to eq([])
    end

    it 'concatenates user ids for each group including missing groups as empty' do
      Current.escalation_agent_group_list = { 1 => [10], 2 => [20, 21] }
      result = described_class.calculate_agents_for_xla_level(
        { ag_list: [1, 99, 2] },
        entity: entity,
        escalation_config: {}
      )
      expect(result).to eq([10, 20, 21])
    end
  end

  describe 'collect_all_ag_list_group_ids (private)' do
    it 'skips non-hash values and uniqs group ids from ag_list' do
      config = { '1' => 'broken', '2' => { 'ag_list' => [3, 3, '4'] } }
      expect(described_class.send(:collect_all_ag_list_group_ids, config)).to eq([3, 4])
    end
  end

  describe 'agent_group_pluck_rows (private)' do
    it 'plucks agent_groups for notif_true_ids when present' do
      ag_relation = double('agent_groups_rel')
      workspace = double('workspace', agent_groups: ag_relation)
      scoped = double('scoped')
      allow(ag_relation).to receive(:where).with(group_id: [7]).and_return(scoped)
      allow(scoped).to receive(:pluck).with(:group_id, :user_id).and_return([[7, 11], [7, 12]])

      rows = described_class.send(:agent_group_pluck_rows, workspace, [7], [])
      expect(rows).to eq([[7, 11], [7, 12]])
    end

    it 'skips pluck for notif_true_ids when empty and still plucks observer=false rows' do
      ag_relation = double('agent_groups_rel')
      workspace = double('workspace', agent_groups: ag_relation)
      rel_false = double('rel_false')
      allow(ag_relation).to receive(:where).with(group_id: [2], observer: false).and_return(rel_false)
      allow(rel_false).to receive(:pluck).with(:group_id, :user_id).and_return([[2, 20]])

      rows = described_class.send(:agent_group_pluck_rows, workspace, [], [2])
      expect(rows).to eq([[2, 20]])
    end
  end

  describe 'agent_id_from_groups (private implementation detail)' do
    it 'returns {} when group_ids is blank' do
      workspace = double('workspace')
      expect(described_class.send(:agent_id_from_groups, workspace, [])).to eq({})
    end

    it 'deduplicates user ids per group when pluck returns duplicates' do
      ag_relation = double('ag_rel')
      group = double('group', id: 5, observer_notification: true)
      workspace = double('workspace', groups_from_cache: [group], agent_groups: ag_relation)
      allow(ag_relation).to receive(:where).with(group_id: [5]).and_return(ag_relation)
      allow(ag_relation).to receive(:pluck).with(:group_id, :user_id).and_return([[5, 7], [5, 7], [5, 8]])
      expect(described_class.send(:agent_id_from_groups, workspace, [5])).to eq(5 => [7, 8])
    end

    it 'plucks observer=false members only for groups with observer_notification false' do
      ag_relation = double('ag_rel')
      true_group = double('group', id: 1, observer_notification: true)
      false_group = double('group', id: 2, observer_notification: false)
      workspace = double('workspace', groups_from_cache: [true_group, false_group], agent_groups: ag_relation)

      rel_true = double('rel_true')
      rel_false = double('rel_false')
      allow(ag_relation).to receive(:where).with(group_id: [1]).and_return(rel_true)
      allow(rel_true).to receive(:pluck).with(:group_id, :user_id).and_return([[1, 10]])

      allow(ag_relation).to receive(:where).with(group_id: [2], observer: false).and_return(rel_false)
      allow(rel_false).to receive(:pluck).with(:group_id, :user_id).and_return([[2, 20]])

      expect(described_class.send(:agent_id_from_groups, workspace, [1, 2])).to eq(1 => [10], 2 => [20])
    end

    it 'returns {} when cached groups list is empty for the given ids' do
      workspace = double('workspace', groups_from_cache: [], agent_groups: double('ag'))
      expect(described_class.send(:agent_id_from_groups, workspace, [1])).to eq({})
    end
  end
end
