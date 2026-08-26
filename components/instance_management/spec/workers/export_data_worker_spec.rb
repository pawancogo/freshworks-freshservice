# frozen_string_literal: true
require 'rails_helper'

RSpec.describe InstanceManagement::ExportDataWorker, type: :worker do
  let(:worker) { described_class.new }
  let(:config_set) { double('ConfigSet', id: 1, configuration_set?: false, target_cloned_instance: double('ClonedInstance', cloned_account_id: 2), workspace_id: 1, created_by: 1) }
  let(:monolithic_service_id) { 99 }
  let(:data_exporter) { double('DataExporter', perform: true) }
  let(:account) { double('Account', id: 1, users: double(find_by: double('User', make_current: true))) }
  let(:workspace) { double('Workspace', display_id: 1, make_current: true) }
  let(:dependency_calculator_worker) { double('DependencyCalculatorWorker', perform: true) }

  before do
    stub_const('InstanceService', double('InstanceService', itil_desk_service: double(pick: monolithic_service_id)))
    allow(Rails.logger).to receive(:info)
    allow(worker).to receive(:update_service_status)
    allow(worker).to receive(:export_bo_referred_entity)
    allow(InstanceManagement::Core::DataExporter).to receive(:new).and_return(data_exporter)
  end

  it 'logs and updates status for monolithic export' do
    expect(Rails.logger).to receive(:info).with(/Invoke itildesk for data ConfigSet ID=1/)
    expect(worker).to receive(:update_service_status).with(config_set, monolithic_service_id, InstanceManagement::InternalInstanceConfig::Constants::STATUS[:DATA_EXPORT_STARTED])
    expect(worker).to receive(:export_bo_referred_entity).with(config_set)
    expect(InstanceManagement::Core::DataExporter).to receive(:new).with(target_account_id: 2, config_set: config_set, clone_flow: true).and_return(data_exporter)
    expect(data_exporter).to receive(:perform)
    expect(Rails.logger).to receive(:info).with(/Invoke completed for itildesk for data ConfigSet ID=1/)
    expect(worker).to receive(:update_service_status).with(config_set, monolithic_service_id, InstanceManagement::InternalInstanceConfig::Constants::STATUS[:DATA_EXPORT_PROCESSED])
    worker.send(:trigger_monolithic_export, config_set)
  end

  it 'skips export_bo_referred_entity and DataExporter if configuration_set? is true' do
    allow(config_set).to receive(:configuration_set?).and_return(true)
    expect(worker).not_to receive(:update_service_status).with(config_set, monolithic_service_id, InstanceManagement::InternalInstanceConfig::Constants::STATUS[:DATA_EXPORT_STARTED])
    expect(worker).not_to receive(:export_bo_referred_entity)
    expect(InstanceManagement::Core::DataExporter).not_to receive(:new)
    expect(Rails.logger).to receive(:info).with(/Invoke itildesk for data ConfigSet ID=1/)
    expect(Rails.logger).to receive(:info).with(/Invoke completed for itildesk for data ConfigSet ID=1/)
    expect(worker).to receive(:update_service_status).with(config_set, monolithic_service_id, InstanceManagement::InternalInstanceConfig::Constants::STATUS[:DATA_EXPORT_PROCESSED])
    worker.send(:trigger_monolithic_export, config_set)
  end

  it 'calls DependencyCalculatorWorker with correct arguments and creates csi for remote dependency' do
    args = { account_id: 1, config_set_id: 1 }
    allow(Account).to receive(:fetch_by_id).and_return(account)
    allow(account).to receive(:make_current)
    allow(InstanceManagement::ConfigSet).to receive(:find_by).and_return(config_set)
    allow(Workspace).to receive(:find_by).and_return(workspace)
    allow(ActsAsTenant).to receive(:current_tenant=)
    allow(Sharding).to receive(:select_shard_of).and_yield
    allow(InstanceManagement::DependencyCalculatorWorker).to receive(:new).and_return(dependency_calculator_worker)
    allow(worker).to receive(:create_csi_for_remote_dependency)
    allow(MicroserviceFlowService).to receive(:initiate_remote_clones)
    allow(worker).to receive(:trigger_monolithic_export)

    expect(InstanceManagement::DependencyCalculatorWorker).to receive(:new).and_return(dependency_calculator_worker)
    expect(dependency_calculator_worker).to receive(:perform).with({
      account_id: 1,
      acts_as_tenant: true,
      action: :populate
    })
    expect(worker).to receive(:create_csi_for_remote_dependency)

    worker.perform(args)
  end

  it 'calls MicroserviceFlowService and trigger_monolithic_export after dependency calculation' do
    args = { account_id: 1, config_set_id: 1 }
    allow(Account).to receive(:fetch_by_id).and_return(account)
    allow(account).to receive(:make_current)
    allow(InstanceManagement::ConfigSet).to receive(:find_by).and_return(config_set)
    allow(Workspace).to receive(:find_by).and_return(workspace)
    allow(ActsAsTenant).to receive(:current_tenant=)
    allow(Sharding).to receive(:select_shard_of).and_yield
    allow(InstanceManagement::DependencyCalculatorWorker).to receive(:new).and_return(dependency_calculator_worker)
    allow(worker).to receive(:create_csi_for_remote_dependency)
    allow(MicroserviceFlowService).to receive(:initiate_remote_clones)
    allow(worker).to receive(:trigger_monolithic_export)

    expect(Rails.logger).to receive(:info).with(/Invoke Microservice for data ConfigSet ID=1/)
    expect(MicroserviceFlowService).to receive(:initiate_remote_clones).with(config_set, InstanceManagement::InternalInstanceConfig::Constants::CLONE_TYPES[:CONFIGURATION_DATA])
    expect(worker).to receive(:trigger_monolithic_export).with(config_set)

    worker.perform(args)
  end
end
