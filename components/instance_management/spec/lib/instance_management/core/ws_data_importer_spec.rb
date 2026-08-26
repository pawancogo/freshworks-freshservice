# frozen_string_literal: true
require 'spec_helper'

RSpec.describe InstanceManagement::Core::WsDataImporter do
  let(:target_workspace) { double('Workspace', name: 'HR', make_current: true, business_workspace?: false) }
  let(:source_workspace) { double('Workspace', name: 'IT') }
  before do
    allow_any_instance_of(described_class).to receive(:download_bulk_dump_and_extract)
    config_set = double('ConfigSet', target_workspace: target_workspace, source_workspace: source_workspace)
    @importer = described_class.new(config_set: config_set)
    allow(@importer).to receive(:init_workspace_configuration_cache)
    allow(@importer).to receive(:update_config_set_status)
    allow(Time).to receive(:use_zone).and_yield
  end

  describe '#perform with business workspace module' do
    before do
      cloned_instance = Account.current.current_instance || FactoryBot.create(:cloned_instance, { name: 'Prod', status: 'completed' })
      config_set = FactoryBot.create(:config_set, target_instance_id: cloned_instance.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      allow(config_set).to receive(:target_workspace).and_return(Account.current.global_workspace_from_cache)
      @ws_importer = described_class.new(config_set: config_set)
    end

    it 'should not execute import_module method' do
      allow_any_instance_of(Workspace).to receive(:business_workspace?).and_return(true)
      allow_any_instance_of(InstanceManagement::InstanceConfigurationHelper).to receive(:filtered_local_module_order).and_return({'ProblemClosureRulesConfiguration' => { non_bs_template: true }})
      allow(InstanceManagement::InstanceModulesConfiguration).to receive(:instance_configurations).and_return({ 'ProblemClosureRulesConfiguration' => { non_bs_template: true } })
      expect(@ws_importer).not_to receive(:import_module)
      @ws_importer.perform
    end

    it 'should not execute import_module method' do
      allow_any_instance_of(Workspace).to receive(:business_workspace?).and_return(false)
      allow_any_instance_of(InstanceManagement::InstanceConfigurationHelper).to receive(:filtered_local_module_order).and_return({'ProblemClosureRulesConfiguration' => { non_bs_template: true }})
      allow(InstanceManagement::InstanceModulesConfiguration).to receive(:instance_configurations).and_return({ 'ProblemClosureRulesConfiguration' => { non_bs_template: true } })
      expect(@ws_importer).to receive(:import_module)
      @ws_importer.perform
    end

    it 'should not execute import_module method' do
      allow_any_instance_of(Workspace).to receive(:business_workspace?).and_return(true)
      allow_any_instance_of(InstanceManagement::InstanceConfigurationHelper).to receive(:filtered_local_module_order).and_return({'ProblemClosureRulesConfiguration' => { non_bs_template: false }})
      allow(InstanceManagement::InstanceModulesConfiguration).to receive(:instance_configurations).and_return({ 'ProblemClosureRulesConfiguration' => { non_bs_template: false } })
      expect(@ws_importer).to receive(:import_module)
      @ws_importer.perform
    end

    it 'should not execute import_module method' do
      allow_any_instance_of(Workspace).to receive(:business_workspace?).and_return(false)
      allow_any_instance_of(InstanceManagement::InstanceConfigurationHelper).to receive(:filtered_local_module_order).and_return({'ProblemClosureRulesConfiguration' => { non_bs_template: false }})
      allow(InstanceManagement::InstanceModulesConfiguration).to receive(:instance_configurations).and_return({ 'ProblemClosureRulesConfiguration' => { non_bs_template: false } })
      expect(@ws_importer).to receive(:import_module)
      @ws_importer.perform
    end
  end
end
