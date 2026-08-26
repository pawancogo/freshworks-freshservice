# frozen_string_literal: true
require 'spec_helper'

RSpec.describe InstanceManagement::ManageConfigurationWorker, type: :worker, instance_management: true do
  describe 'Manage Configuration' do
    it 'Should not populate for non esm accounts' do
      allow_any_instance_of(Csat::SurveySandboxService).to receive(:list).and_return({ 'surveys' => [] })
      args = {
        account_id: Account.current.id,
        action: 'populate',
        acts_as_tenant: true
      }
      described_class.new.perform(args)
    end

    it 'Should not populate for cloned accounts' do
      allow_any_instance_of(Csat::SurveySandboxService).to receive(:list).and_return({ 'surveys' => [] })
      allow_any_instance_of(Account).to receive(:cloned_account?).and_return(true)
      args = {
          account_id: Account.current.id,
          action: 'populate',
          acts_as_tenant: true
        }
      described_class.new.perform(args)
    end

    it 'should populate configuration for workspace fields' do
      args = {account_id: Account.current.id, action: 'populate', acts_as_tenant: true}
      test_instance = described_class.new
      allow_any_instance_of(Account).to receive(:instance_configurations).and_return(InstanceManagement::InstanceConfiguration.none)
      allow_any_instance_of(Account).to receive(:instance_configuration_dependencies).and_return(InstanceManagement::InstanceConfigurationDependency.none)
      allow_any_instance_of(Account).to receive(:workspaces_from_cache).and_return([])
      allow(SidekiqWorker).to receive(:enqueue).and_return(SecureRandom.hex)
      allow_any_instance_of(MigrationService::Steps::OrganizeWs::PopulateImConfiguration).to receive(:verify).and_return(true)
      allow(test_instance).to receive(:populate_configurations).and_return(nil)
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)

      expect_any_instance_of(Workspace).to receive(:pop_rem_ws_field_configs).with(:populate_configuration)
      test_instance.populate_config(args)
    end

    it 'should populate configuration for workspace fields even when sandboxsdk flag enabled' do
      @monolithic_service_rec = InstanceService.find_or_initialize_by(name: 'Freshservice', host_url: 'mainservice.freshservice.com/instance-management/sdk')
      @monolithic_service_rec.save!

      additional_data = { 'microservices_meta' => { @monolithic_service_rec.id.to_s => { 'status' => InstanceManagement::InternalInstanceConfig::Constants::STATUS[:CONFIGURATION_SYNC_STARTED] } } }
      @config_set = InstanceManagement::ConfigSet.new(id: 1, account_id: Account.current.id, source_account_id: account.id, target_account_id: 100,
                                                    name: 'sample config_set', workspace_id: 1, operation_type: :export_set, status: :in_progress, created_by: Account.current.users.first.id, additional_data: additional_data)

      allow(InstanceManagement::ConfigSet).to receive(:find_by).with(id: 1).and_return(@config_set)
      allow(MicroserviceFlowService).to receive(:update_microservice_status).with(id: 1).and_return(@config_set)

      expect(MicroserviceFlowService).to receive(:update_microservice_status).twice
      expect(MicroserviceFlowService).to receive(:initiate_remote_clones).once

      args = {account_id: Account.current.id, action: 'populate', acts_as_tenant: true, config_set_id: 1}
      test_instance = described_class.new
      allow_any_instance_of(Account).to receive(:er_sandbox_sdk?).and_return(true)
      allow_any_instance_of(Account).to receive(:instance_configurations).and_return(InstanceManagement::InstanceConfiguration.none)
      allow_any_instance_of(Account).to receive(:instance_configuration_dependencies).and_return(InstanceManagement::InstanceConfigurationDependency.none)
      allow_any_instance_of(Account).to receive(:workspaces_from_cache).and_return([])
      allow(SidekiqWorker).to receive(:enqueue).and_return(SecureRandom.hex)
      allow_any_instance_of(MigrationService::Steps::OrganizeWs::PopulateImConfiguration).to receive(:verify).and_return(true)
      allow(test_instance).to receive(:populate_configurations).and_return(nil)
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)

      expect_any_instance_of(Workspace).to receive(:pop_rem_ws_field_configs).with(:populate_configuration)
      test_instance.populate_config(args)
    end

    it 'should remove configuration for workspace fields' do
      args = {account_id: Account.current.id, action: 'populate', acts_as_tenant: true}
      test_instance = described_class.new
      allow_any_instance_of(Account).to receive(:instance_configurations).and_return(InstanceManagement::InstanceConfiguration.none)
      allow_any_instance_of(Account).to receive(:instance_configuration_dependencies).and_return(InstanceManagement::InstanceConfigurationDependency.none)
      allow_any_instance_of(Account).to receive(:workspaces_from_cache).and_return([])
      allow(SidekiqWorker).to receive(:enqueue).and_return(SecureRandom.hex)
      allow_any_instance_of(MigrationService::Steps::OrganizeWs::PopulateImConfiguration).to receive(:verify).and_return(true)
      allow(test_instance).to receive(:populate_configurations).and_return(nil)
      allow(Workspace).to receive(:single_workspace_mode).and_return(true)

      expect_any_instance_of(Workspace).to receive(:pop_rem_ws_field_configs).with(:remove_configuration)
      test_instance.populate_config(args)
    end

    it 'should validate populate_configurations' do
      handler_modules = {
        'AccountAdditionalConfiguration' => {
          global: true
        },
        'TicketFieldConfiguration' => {
          local: true,
          global: true
        },
        'TicketPicklistConfiguration' => {

        }
      }

      result = InstanceManagement::ManageConfigurationWorker.new.populate_configurations(handler_modules)

      expect(result.present?).to eq(true)
    end

    it 'should populate configurations for global and local workspaces' do
      args = {account_id: Account.current.id, action: 'populate', acts_as_tenant: true}
      test_instance = described_class.new
      allow_any_instance_of(Account).to receive(:instance_configurations).and_return(InstanceManagement::InstanceConfiguration.none)
      allow_any_instance_of(Account).to receive(:instance_configuration_dependencies).and_return(InstanceManagement::InstanceConfigurationDependency.none)
      allow_any_instance_of(Account).to receive(:workspaces_from_cache).and_return(Account.current.workspaces.where(display_id: [1, 2]))
      allow(SidekiqWorker).to receive(:enqueue).and_return(SecureRandom.hex)
      allow(test_instance).to receive(:populate_configurations).and_return(nil)
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)

      expect_any_instance_of(Workspace).to receive(:pop_rem_ws_field_configs).with(:populate_configuration)
      test_instance.populate_config(args)
    end
  end
end
