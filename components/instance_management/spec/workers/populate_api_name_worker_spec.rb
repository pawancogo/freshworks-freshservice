# frozen_string_literal: true
require 'spec_helper'

RSpec.describe InstanceManagement::PopulateApiNameWorker, type: :worker, instance_management: true do
  it 'should populate api_name with robustness' do
    RSpec::Mocks.with_temporary_scope do
      account = Account.current
      allow_any_instance_of(MigrationService::Steps::OrganizeWs::ApiNamePopulator).to receive(:perform).and_return(true)
      allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:save).with(validate: false).and_return(true)
      described_class.new.perform({account_id: account.id })
    end
  end

  it 'should populate api_name with robustness with update_ic_and_csi flag' do
    RSpec::Mocks.with_temporary_scope do
      account = Account.current
      instance = account.current_instance || FactoryBot.create(:cloned_instance)
      instance.completed!
      config_set = account.config_sets.new(name: 'one',  workspace_id: 1, target_workspace_id: 2, source_account_id: account.id, target_account_id: account.id, source_instance_id: instance.id, target_instance_id: instance.id, operation_type: 2, operation_context: InstanceManagement::ConfigSet.operation_contexts[:workspace_migration], status: 0)
      config_set.save
      account.config_set_items.new(workspace_api_name: 'global', config_set_id: config_set.id, entity_api_name: 'apple', entity_type: 'Department', module_type: 'DepartmentConfiguration', title: 'apple').save
      account.config_set_items.new(workspace_api_name: 'global', config_set_id: config_set.id, entity_api_name: 'banana', entity_type: 'Department', module_type: 'DepartmentConfiguration', title: 'banana').save
      account.instance_configurations.new(workspace_api_name: 'global', entity_id: 1, entity_api_name: 'apple', module_type: 'DepartmentConfiguration', 'entity_type': 'Department', title: 'apple').save
      allow_any_instance_of(MigrationService::Steps::OrganizeWs::ApiNamePopulator).to receive(:perform).and_return(true)
      allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:save).with(validate: false).and_return(true)
      described_class.new.perform({account_id: account.id, update_ic_and_csi: true})
    end
  end

  it 'should catch an exception' do
    RSpec::Mocks.with_temporary_scope do
      account = Account.current
      allow_any_instance_of(MigrationService::Steps::OrganizeWs::ApiNamePopulator).to receive(:perform).and_raise(StandardError)
      expect { described_class.new.perform({account_id: account.id }) }.not_to raise_error
    end
  end

  it 'calls config set creation, updates meta, enqueues ManageConfigurationWorker, and updates config set items api names' do
    RSpec::Mocks.with_temporary_scope do
      account = Account.current
      config_set = double('ConfigSet', id: 123)
      allow(Account).to receive(:current).and_return(account)
      allow(ActsAsTenant).to receive(:current_tenant=)
      allow_any_instance_of(described_class).to receive(:update_config_set_items_entity_ids)
      allow_any_instance_of(described_class).to receive(:update_config_set_items_api_names)
      allow_any_instance_of(described_class).to receive(:create_configuration_config_set).and_return(config_set)
      expect(MicroserviceFlowService).to receive(:update_services_meta).with(config_set)
      manage_worker = double('ManageConfigurationWorker')
      expect(InstanceManagement::ManageConfigurationWorker).to receive(:new).and_return(manage_worker)
      expect(manage_worker).to receive(:perform).with(hash_including(account_id: account.id, acts_as_tenant: true, action: :populate, config_set_id: 123, status_update: false))
      expect_any_instance_of(described_class).to receive(:update_config_set_items_api_names).with(account)
      described_class.new.send(:perform, { account_id: account.id, update_ic_and_csi: true })
    end
  end

  it 'calls update_config_set_items_api_names if update_ic_and_csi is set' do
    RSpec::Mocks.with_temporary_scope do
      account = Account.current
      allow(Account).to receive(:current).and_return(account)
      allow(ActsAsTenant).to receive(:current_tenant=)
      allow_any_instance_of(described_class).to receive(:create_configuration_config_set).and_return(double('ConfigSet', id: 123))
      allow(MicroserviceFlowService).to receive(:update_services_meta)
      allow_any_instance_of(InstanceManagement::ManageConfigurationWorker).to receive(:perform)
      expect_any_instance_of(described_class).to receive(:update_config_set_items_api_names).with(account)
      described_class.new.send(:perform, { account_id: account.id, update_ic_and_csi: true })
    end
  end

  it 'should not call update_config_set_items_api_names if update_ic_and_csi is not set' do
    RSpec::Mocks.with_temporary_scope do
      account = Account.current
      allow(Account).to receive(:current).and_return(account)
      allow(ActsAsTenant).to receive(:current_tenant=)
      allow_any_instance_of(described_class).to receive(:create_configuration_config_set).and_return(double('ConfigSet', id: 123))
      allow(MicroserviceFlowService).to receive(:update_services_meta)
      allow_any_instance_of(InstanceManagement::ManageConfigurationWorker).to receive(:perform)
      described_class.new.send(:perform, { account_id: account.id, update_ic_and_csi: false })
    end
  end
end
