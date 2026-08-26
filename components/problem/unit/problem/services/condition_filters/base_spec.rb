# frozen_string_literal: true

# Provide minimal parents to satisfy inheritance without requiring other files.
module Shared
  module Services
    module ConditionFilters
      class Base
        def initialize(*args, **kwargs); end
      end unless defined?(Shared::Services::ConditionFilters::Base)
      class ItilModules < Shared::Services::ConditionFilters::Base; end unless defined?(Shared::Services::ConditionFilters::ItilModules)
    end
  end
end

require "#{ROOT}/components/problem/lib/problem/services/condition_filters/base"

RSpec.describe Problem::Services::ConditionFilters::Base, type: :unit do
  let(:fields_cache) { [:f1, :f2] }
  let(:workspace) { double('TestWorkspace', problem_fields_from_cache: fields_cache) }
  let(:constants_mod) { 'Problem::Services::ConditionFilters::FieldsData::Constants' }

  subject(:service) do
    obj = described_class.allocate
    obj.instance_variable_set(:@workspace, workspace)
    obj
  end

  describe '#initialize' do
    it 'sets workspace and constants and calls super' do
      stub_const('Workspace', Class.new) unless defined?(Workspace)
      allow(Workspace).to receive(:current).and_return(workspace)
      stub_const('Problem::Services::ConditionFilters::FieldsData::Constants', Module.new)
      allow_any_instance_of(Shared::Services::ConditionFilters::ItilModules).to receive(:initialize) do |inst, *_args|
        inst.instance_variable_set(:@super_called, true)
      end
      instance = described_class.new
      expect(instance.instance_variable_get(:@workspace)).to eq(workspace)
      expect(instance.instance_variable_get(:@super_called)).to eq(true)
    end
  end

  describe '#module_name' do
    it 'returns :problem' do
      expect(service.send(:module_name)).to eq(:problem)
    end
  end

  describe '#fields_in_module' do
    it 'returns fields from workspace cache' do
      expect(service.send(:fields_in_module)).to eq(fields_cache)
      expect(workspace).to have_received(:problem_fields_from_cache).once
    end
  end

  describe '#meta_fields_present?' do
    it 'always returns true' do
      expect(service.send(:meta_fields_present?)).to eq(true)
    end
  end

  describe '#meta_fields_detailed_info' do
    it 'pushes field info for each configured meta field' do
      new_mod = Module.new
      stub_const(constants_mod, new_mod)
      allow(new_mod).to receive(:problem_analysis_solution_fields).and_return([:a_field, :b_field])
      expect(service).to receive(:push_field_info_to_choices).with(:a_field)
      expect(service).to receive(:push_field_info_to_choices).with(:b_field)
      expect(service).to receive(:workspace_meta_info)
      service.send(:meta_fields_detailed_info)
    end
  end

  describe '#conditions_data' do
    it 'loads conditions and returns @module_data' do
      expect(service).to receive(:load_conditions) do
        service.instance_variable_set(:@module_data, { data: :ok })
      end
      expect(service.conditions_data).to eq({ data: :ok })
    end
  end

  describe '#filtered_workspace_choices' do
    let(:workspace_interface) { double('WorkspaceInterface') }
    let(:workspace_choices) { { 1 => 'Workspace 1', 2 => 'Workspace 2', 3 => 'Workspace 3' } }

    before do
      service.instance_variable_set(:@workspace_interface, workspace_interface)
    end

    it 'calls workspace_choices_for_business_rules with non_business_workspace_ids' do
      allow(workspace_interface).to receive(:workspace_choices_for_business_rules).and_return(workspace_choices)
      service.send(:filtered_workspace_choices)
      expect(workspace_interface).to have_received(:workspace_choices_for_business_rules).with(filter_type: :non_business_workspaces)
    end

    it 'returns the result from workspace_choices_for_business_rules' do
      allow(workspace_interface).to receive(:workspace_choices_for_business_rules).with(filter_type: :non_business_workspaces).and_return(workspace_choices)
      result = service.send(:filtered_workspace_choices)
      expect(result).to eq(workspace_choices)
    end

    it 'handles empty non_business_workspace_ids' do
      allow(workspace_interface).to receive(:workspace_choices_for_business_rules).with(filter_type: :non_business_workspaces).and_return({})
      result = service.send(:filtered_workspace_choices)
      expect(result).to eq({})
      expect(workspace_interface).to have_received(:workspace_choices_for_business_rules).with(filter_type: :non_business_workspaces)
    end

    it 'passes workspace_ids parameter correctly to workspace_choices_for_business_rules' do
      allow(workspace_interface).to receive(:workspace_choices_for_business_rules).with(filter_type: :non_business_workspaces).and_return({ 5 => 'WS5', 10 => 'WS10', 15 => 'WS15' })
      result = service.send(:filtered_workspace_choices)
      expect(result).to eq({ 5 => 'WS5', 10 => 'WS10', 15 => 'WS15' })
      expect(workspace_interface).to have_received(:workspace_choices_for_business_rules).with(filter_type: :non_business_workspaces)
    end
  end
end
