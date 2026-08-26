# frozen_string_literal: true

# Provide minimal Base so the helper can extend it
module WorkspaceStrategies
  module Helpers
    module Base; end
  end
end

require "#{ROOT}/lib/workspace_strategies/helpers/requester_group"

RSpec.describe WorkspaceStrategies::Helpers::RequesterGroup, type: :unit do
  describe '#allowed_keys' do
    it 'returns expected keys' do
      expect(described_class.send(:allowed_keys)).to eq(%i[filterable_workspace_ids field_condition_allowed? filter_component_choices filtered_requester_groups])
    end
  end

  describe 'MSP helpers' do
    it 'msp_filterable_workspace_ids appends global workspace id when present' do
      stub_const('Workspace::GLOBAL_WORKSPACE_DISPLAY_ID', 99)
      expect(described_class.send(:msp_filterable_workspace_ids, [1, 2])).to eq([1, 2, 99])
    end

    it 'msp_filterable_workspace_ids returns nil when input is nil' do
      expect(described_class.send(:msp_filterable_workspace_ids, nil)).to be_nil
    end

    it 'msp_field_condition_allowed? depends on current workspace global/local fields' do
      stub_const('Workspace', Class.new) unless defined?(Workspace)
      allow(Workspace).to receive(:current).and_return(double('Workspace', global_workspace?: true))
      allow(described_class).to receive(:msp_global_fields).and_return(%w(x))
      expect(described_class.send(:msp_field_condition_allowed?, 'x')).to eq(true)

      allow(Workspace).to receive(:current).and_return(double('Workspace', global_workspace?: false))
      allow(described_class).to receive(:msp_local_fields).and_return(%w(y))
      expect(described_class.send(:msp_field_condition_allowed?, 'y')).to eq(true)
      expect(described_class.send(:msp_field_condition_allowed?, 'x')).to eq(false)
    end

    it 'msp_filter_component_choices returns empty hash' do
      expect(described_class.send(:msp_filter_component_choices)).to eq({})
    end
  end

  describe 'ITSM helpers' do
    it 'itsm_filterable_workspace_ids returns cached GLOBAL_WORKSPACE_DISPLAY_ID' do
      stub_const('Workspace::GLOBAL_WORKSPACE_DISPLAY_ID', 5)
      expect(described_class.send(:itsm_filterable_workspace_ids, [1])).to eq(5)
      # cached value reused
      stub_const('Workspace::GLOBAL_WORKSPACE_DISPLAY_ID', 6)
      expect(described_class.send(:itsm_filterable_workspace_ids, [1])).to eq(5)
    end

    it 'itsm_field_condition_allowed? checks against itsm_global_fields' do
      allow(described_class).to receive(:itsm_global_fields).and_return(%w(a b))
      expect(described_class.send(:itsm_field_condition_allowed?, 'a')).to eq(true)
      expect(described_class.send(:itsm_field_condition_allowed?, 'z')).to eq(false)
    end

    it 'itsm_filter_component_choices returns id=>unescaped_name from requester_groups' do
      account = double('Account')
      group1 = double('RequesterGroup', id: 1, name: 'HQ &amp; North')
      group2 = double('RequesterGroup', id: 2, name: 'BR')
      rel = double('Relation')
      stub_const('Account', Class.new) unless defined?(Account)
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:requester_groups).and_return(rel)
      allow(rel).to receive(:select).with(:id, :name).and_return([group1, group2])
      expect(described_class.send(:itsm_filter_component_choices)).to eq({ 1 => 'HQ & North', 2 => 'BR' })
    end

    it 'exposes configured field lists' do
      expect(described_class.send(:itsm_global_fields)).to eq(%w(departments location reporting_manager_id))
      expect(described_class.send(:msp_global_fields)).to eq(%w(belongs_to_workspace_ids))
      expect(described_class.send(:msp_local_fields)).to eq(%w(departments location reporting_manager_id))
    end
  end
end
