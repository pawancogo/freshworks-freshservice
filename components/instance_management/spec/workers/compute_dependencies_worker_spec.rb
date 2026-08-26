# frozen_string_literal: true
require 'spec_helper'

RSpec.describe InstanceManagement::ComputeDependenciesWorker, type: :worker, instance_management: true do
  include GroupHelper
  include Itil::RequesterGroupHelper

  before do
    @account.features.instance_management.create
    newrelic_begin_rescue do
      ActiveRecord::Base.connection.execute("insert into features(type, account_id) values ('InstanceManagementEnableFeature' , #{@account.id})")
    end
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:can_populate_configuration?).and_return(true)
  end

  describe 'Compute dependencies' do
    it 'Should compute dependencies for user' do
      allow_any_instance_of(Workspace).to receive(:display_id).and_return(1)
      allow_any_instance_of(Account).to receive(:instance_management_enabled?).and_return(true)
      new_user = add_new_user(Account.current)
      new_user.safe_send(:populate_configuration)
      args = {
        configuration_id: new_user.configuration.id,
        account_id: Account.current.id,
        acts_as_tenant: true
      }
      described_class.new.perform(args)
    end

    it 'Should compute dependencies for group' do
      allow_any_instance_of(Workspace).to receive(:display_id).and_return(2)
      allow_any_instance_of(Account).to receive(:instance_management_enabled?).and_return(true)
      group = create_group(Account.current)
      group.safe_send(:populate_configuration)
      args = {
        configuration_id: group.configuration.id,
        account_id: Account.current.id,
        acts_as_tenant: true
      }
      described_class.new.perform(args)
    end

    it 'Should compute dependencies for requester group when instance cloned is not complete' do
      allow_any_instance_of(Account).to receive(:instance_management_enabled?).and_return(false)
      requester = add_new_user(Account.current)
      allow_any_instance_of(Account).to receive(:instance_management_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:cloned_instance).and_return(FactoryBot.create(:cloned_instance, {cloned_account_id: Faker::Number.number(digits: 6), created_by: requester.api_name, updated_by: requester.api_name, status: InstanceManagement::ClonedInstance.statuses[:completed]}))
      allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:status).and_return(InstanceManagement::ClonedInstance.statuses[:completed])
      filters = [{'name' => 'reporting_manager_id', 'operator' => 'includes_any', 'value' => ["#{requester.id}"], 'field_type' => 'custom_operator_list'}]
      req_group = add_requester_group(Account.current, filters: filters, match_type: 'any')
      req_group.safe_send(:populate_configuration)
      args = {
        configuration_id: req_group.configuration.id,
        account_id: Account.current.id,
        acts_as_tenant: true
      }
      described_class.new.perform(args)
    end

    it 'Should not calculate dependencies unless config_set' do
      Account.current.cloned_instances.other_active_instances.delete_all
      cloned_instance = FactoryBot.create(:cloned_instance, { name: 'Prod', status: 'completed', cloned_account_id: Account.last.id + 1 })
      config_set = FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: cloned_instance.id })
      InstanceManagement::CalculateMissingDependencies.new.perform({config_set_id: config_set.id})
      res = InstanceManagement::CalculateMissingDependencies.new.perform({config_set_id: Faker::Number.number(digits: 4)})
      expect(res).to eq(nil)
    end

    it 'Should compute dependencies for requester group when instance cloned is not completed' do
      allow_any_instance_of(Account).to receive(:instance_management_enabled?).and_return(false)
      requester = add_new_user(Account.current)
      allow_any_instance_of(Account).to receive(:instance_management_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:cloned_instance).and_return(FactoryBot.create(:cloned_instance, {cloned_account_id: Faker::Number.number(digits: 6), created_by: requester.api_name, updated_by: requester.api_name}))
      filters = [{'name' => 'reporting_manager_id', 'operator' => 'includes_any', 'value' => ["#{requester.id}"], 'field_type' => 'custom_operator_list'}]
      req_group = add_requester_group(Account.current, filters: filters, match_type: 'any')
      req_group.safe_send(:populate_configuration)
      args = {
        configuration_id: req_group.configuration.id,
        account_id: Account.current.id,
        acts_as_tenant: true
      }
      described_class.new.perform(args)
    end

    it 'should not compute depencies for remote models' do
      allow_any_instance_of(Workspace).to receive(:display_id).and_return(2)
      allow_any_instance_of(Account).to receive(:instance_management_enabled?).and_return(true)
      group = create_group(Account.current)
      instance_service = FactoryBot.create(:instance_service, name: 'test', host_url: 'http://test.com')
      FactoryBot.create(:instance_service_module_mapping, module_name: group.class.name, module_config_name: group.configuration.module_type, instance_service_id: instance_service.id, status: 'active')
      allow(InstanceManagement::InstanceModulesConfiguration).to receive(:instance_configurations).and_return({group.configuration.module_type => {remote: true}})
      args = {
        configuration_id: group.configuration.id,
        account_id: Account.current.id,
        acts_as_tenant: true
      }
      compute_worker = described_class.new
      expect(compute_worker).not_to receive(:create_configuration_dependencies)
      expect(compute_worker.perform(args)).to eq(nil)
    end
  end
end
