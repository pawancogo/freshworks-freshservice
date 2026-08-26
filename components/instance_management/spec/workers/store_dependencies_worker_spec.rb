# frozen_string_literal: true
# spec/workers/instance_management/store_dependencies_worker_spec.rb
require 'spec_helper'

RSpec.describe InstanceManagement::StoreDependenciesWorker, type: :worker do

  before { @agent.make_current }
  before_all do
    @account = Account.first.make_current
    @user = User.first.make_current
    department = Account.current.departments.last
    department_config_params = { entity_type: 'Itil::Department', entity_id: department.id, entity_api_name: department.api_name, module_type: 'DepartmentConfiguration', workspace_api_name: 'global' }
    @department_config = InstanceManagement::InstanceConfiguration.find_by(department_config_params)
    @department_config ||= FactoryBot.create(:instance_configuration, department_config_params)
    user_config1_params = { entity_type: 'User', entity_id: User.second.id, entity_api_name: User.second.api_name, module_type: 'UserConfiguration', workspace_api_name: 'global' }
    @user_config1 = InstanceManagement::InstanceConfiguration.find_by(user_config1_params)
    @user_config1 ||= FactoryBot.create(:instance_configuration, user_config1_params)
    user_config2_params = { entity_type: 'User', entity_id: User.third.id, entity_api_name: User.third.api_name, module_type: 'UserConfiguration', workspace_api_name: 'global' }
    @user_config2 = InstanceManagement::InstanceConfiguration.find_by(user_config2_params)
    @user_config2 ||= FactoryBot.create(:instance_configuration, user_config2_params)
    cloned_instance = Account.current.current_instance || FactoryBot.create(:cloned_instance, { name: 'Prod', status: 'completed' })
    @config_set = FactoryBot.create(:config_set, { workspace_id: Faker::Number.number(digits: 2), target_instance_id: cloned_instance.id })
    @config_set_item = FactoryBot.create(:config_set_item, config_set_id: @config_set.id, account_id: Account.current.id)
    @service_rec = InstanceService.find_or_initialize_by(name: 'test_service', host_url: 'test_service.freshservice.com/instance-management/sdk')
    @service_rec.save!
    @dependencies = [
      { workspace_id: nil, entity_type: 'User', entity_id: 1, module_type: 'UserConfiguration', is_marker: true }.with_indifferent_access
    ]
    @additional_meta = {
      account_id: Account.current.id,
      user_id: User.first.id,
      workspace_id: Workspace.first.id,
      entity_type: 'Itil::Department',
      entity_id: 1,
      module_type: 'DepartmentConfiguration',
      flow_type: nil,
      config_set_id: @config_set.id,
      service_id: @service_rec.id
    }
    @args = { account_id: @additional_meta[:account_id], records: [sample_dependency_params], additional_meta: @additional_meta }
  end

  after(:all) do
    @department_config.destroy
    @department_config.dependencies.destroy_all
    @user_config1.destroy
    @user_config2.destroy
    @config_set.destroy
    @config_set_item.destroy
    @service_rec.destroy
  end

  def sample_dependency_params
    workspace_id = Account.current.global_workspace_from_cache.display_id
    {
      account_id: Account.current.id,
      user_id: User.first.id,
      request_action_type: 'create',
      primary_data: primary_data(workspace_id),
      model_data: model_data(workspace_id),
      sandbox_data: sandbox_data(workspace_id),
      api_name: @department_config.entity_api_name,
      workspace_id: workspace_id,
      model_namespace: 'Itil::Department',
      model_config: 'DepartmentConfiguration'
    }
  end

  def primary_data(workspace_id)
    {
      account_id: Account.current.id,
      model_id: @department_config.entity_id,
      model_namespace: 'Itil::Department',
      model_config: 'DepartmentConfiguration',
      workspace_api_name: 'global'
    }
  end

  def model_data(workspace_id)
    {
      name: 'Demo department 21',
      description: 'Demo department Description',
      domain_names: 'domain.30.com, domain31.com',
      skip_domain_validation: false,
      head_id: 'api_marker://User^1^',
      prime_user_id: 'api_marker://User^2^',
      members: ['api_marker://User^1^', 'api_marker://User^2^'],
      workspace_id: workspace_id,
      api_name: 'demo_department_21'
    }
  end

  def sandbox_data(workspace_id)
    {
      api_markers: [
        user_marker('User^1^', User.second.id, %w[head_id members], workspace_id),
        user_marker('User^2^', User.third.id, %w[prime_user_id members], workspace_id)
      ]
    }
  end

  def user_marker(marker_id, source_value, field_names, workspace_id)
    {
      model_namespace: 'User',
      workspace_id: workspace_id,
      model_config: 'UserConfiguration',
      marker_id: marker_id,
      source_value: source_value,
      field_names: field_names,
      count: field_names.size,
      marker_type: 0
    }
  end

  describe '#perform' do
    context 'ensure block coverage for store_json_data_dump' do
      it 'calls store_json_data_dump with additional_meta when flow_type is clone and config_set_id is present' do
        worker = described_class.new
        args = {
          records: [],
          additional_meta: {
            flow_type: InstanceManagement::Helper::StoreDependenciesUtil::CLONE_TYPE,
            config_set_id: 42
          }
        }
        allow(worker).to receive(:setup_tenant_context).and_return(true)
        allow(worker).to receive(:store_json_data_dump)
        worker.perform(args)
        expect(worker).to have_received(:store_json_data_dump).with(args[:additional_meta])
      end
    end
    context 'with valid dependencies' do
      it 'saves the dependencies when dependent configuration already present' do
        @args[:records][0][:model_data][:workspace_id] = nil
        described_class.new.perform(@args)
        @department_config.reload.dependencies.count.should eq(2)
      end

      it 'set given workspace as current workspace and saves dependencies' do
        described_class.new.perform(@args)
        @department_config.reload.dependencies.count.should eq(2)
      end

      it 'should process for export with clone data if flow is clone' do
        @args[:additional_meta][:flow_type] = 'clone'
        described_class.new.perform(@args)
        @department_config.reload.dependencies.count.should eq(2)
      end

      it 'should not process for export if flow is clone but config set is not present' do
        worker_obj = described_class.new
        # add with for below mock.
        # expect_any_instance_of(InstanceManagement::Modules::Utils::MarkerProcessor).to receive(:update_marker_api_names).exactly(0).times
        expect(worker_obj).to receive(:store_module_data_local).exactly(0).times
        expect(worker_obj).to receive(:incr_redis_processed_data_count).exactly(1).times
        expect(worker_obj).to receive(:update_redis_last_activity_time).exactly(1).times
        expect(worker_obj).to receive(:check_and_update_completion).exactly(1).times
        expect(ActsAsTenant).to receive(:current_tenant=).with(Account.current).exactly(1).times
        expect(ActsAsTenant).to receive(:current_tenant=).with(nil).exactly(1).times
        temp_args = @args.dup
        temp_args[:additional_meta][:flow_type] = 'clone'
        temp_args[:additional_meta][:config_set_id] = nil
        worker_obj.perform(temp_args)
      end

      it 'saves the dependencies when dependent configuration not present and to be fetched from sdk' do
        allow(Account).to receive(:current).and_return(account)
        allow_any_instance_of(described_class).to receive(:instance_config_by_entity_id).and_return(nil)
        return_data = {
          account_id: Account.current.id,
          user_id: User.current.id,
          model_id: 1,
          model_namespace: 'User',
          model_config: 'UserConfiguration',
          request_action_type: 'create',
          entity_api_name: 'prakash_t',
          workspace_id: nil,
          title: 'Prakash T',
          visible: true,
          required: true,
          parent_entity_api_name: nil,
          parent_module_type: nil,
          parent_ws_id: nil
        }.deep_stringify_keys!
        allow_any_instance_of(described_class).to receive(:fetch_instance_config_from_sdk).with(anything, anything).and_return(return_data)
        allow_any_instance_of(described_class).to receive(:save_instance_configuration).and_return(@user_config1, @user_config2)
        allow_any_instance_of(described_class).to receive(:populate_dependent_configuration).and_return(@user_config1, @user_config2)
        dependency_hash = [{ configuration_id: @department_config.id, dependent_configuration_id: @user_config1.id, account_id: Account.current.id },
                           { configuration_id: @department_config.id, dependent_configuration_id: @user_config2.id, account_id: Account.current.id }]
        allow(InstanceManagement::InstanceConfigurationDependency).to receive(:import).with(dependency_hash, { on_duplicate_key_ignore: true, transaction: false }).and_return(double(num_inserts: 1))
        expect(InstanceManagement::InstanceConfigurationDependency).to receive(:import).with(dependency_hash, { on_duplicate_key_ignore: true, transaction: false }).exactly(1).times
        described_class.new.perform(@args)
      end
    end

    context 'with missing dependencies' do
      it 'logs an error message and skip calling building and saving method' do
        allow_any_instance_of(described_class).to receive(:instance_config_by_entity_id).and_return(nil)
        allow_any_instance_of(described_class).to receive(:populate_dependent_configuration).and_return(nil)
        allow_any_instance_of(described_class).to receive(:can_process_clone_data?).and_return(false)
        expect(Rails.logger).to receive(:error).with(/Dependent config: Target record not found for/).exactly(2).times
        expect(Rails.logger).to receive(:error).with('Dependent configurations not present')
        instance = described_class.new
        allow(instance).to receive(:build_dependency_hash)
        allow(instance).to receive(:bulk_save_dependencies)
        instance.perform(@args)
        expect(instance).not_to have_received(:build_dependency_hash)
        expect(instance).not_to have_received(:bulk_save_dependencies)
      end
    end

    context 'when SDK fetch fails' do
      it 'logs an error message' do
        allow_any_instance_of(described_class).to receive(:instance_config_by_entity_id).and_return(nil)
        allow_any_instance_of(described_class).to receive(:fetch_instance_config_from_sdk).with(anything, anything).and_return(nil)
        allow_any_instance_of(described_class).to receive(:can_process_clone_data?).and_return(false)
        expect(Rails.logger).to receive(:error).with(/Service module not found for UserConfiguration/).exactly(2).times
        expect(Rails.logger).to receive(:error).with(/Target record not found/).exactly(2).times
        expect(Rails.logger).to receive(:error).with('Dependent configurations not present')
        described_class.new.perform(@args)
      end
    end
  end

  describe '#fetch_dependencies_ids' do
    context 'when dependencies are present' do
      it 'returns the dependent configuration ids' do
        double_dependencies = [@dependencies.first]
        double_dependencies << { workspace_id: nil, entity_type: 'Itil::Department', entity_id: @department_config.entity_id, module_type: 'DepartmentConfiguration', is_marker: true }.with_indifferent_access
        allow_any_instance_of(described_class).to receive(:instance_config_by_entity_id).with(double_dependencies[0]).and_return(@user_config1)
        allow_any_instance_of(described_class).to receive(:instance_config_by_entity_id).with(double_dependencies[1]).and_return(@department_config)

        result = described_class.new.safe_send(:fetch_dependencies_ids, double_dependencies)
        expect(result).to eq([@user_config1.id, @department_config.id])
      end
    end

    context 'when a dependency is not found' do
      it 'logs an error and skips the dependency' do
        allow_any_instance_of(described_class).to receive(:instance_config_by_entity_id).and_return(nil)
        allow_any_instance_of(described_class).to receive(:populate_dependent_configuration).and_return(nil)
        expect(Rails.logger).to receive(:error).with(/Target record not found/)
        result = described_class.new.safe_send(:fetch_dependencies_ids, @dependencies)
        expect(result).to be_empty
      end
    end

    context 'when a dependency is populated' do
      it 'returns the populated configuration id' do
        allow_any_instance_of(described_class).to receive(:instance_config_by_entity_id).and_return(nil)
        allow_any_instance_of(described_class).to receive(:populate_dependent_configuration).with(@dependencies[0]).and_return(@user_config1)
        result = described_class.new.safe_send(:fetch_dependencies_ids, @dependencies)
        expect(result).to eq([@user_config1.id])
      end
    end
  end

  describe '#build_dependencies_list' do
    let(:worker) { described_class.new }
    let(:workspace_id) { Account.current.global_workspace_from_cache.display_id }
    let(:record) do
      {
        sandbox_data: {
          api_markers: [
            {
              marker_type: 0,
              skip_dependency: false,
              workspace_id: workspace_id,
              model_namespace: 'User',
              source_value: User.second.id,
              model_config: 'UserConfiguration',
              marker_id: 'User^1^'
            },
            {
              marker_type: 0,
              skip_dependency: true,
              workspace_id: workspace_id,
              model_namespace: 'User',
              source_value: User.third.id,
              model_config: 'UserConfiguration',
              marker_id: 'User^2^'
            },
            {
              marker_type: 0,
              workspace_id: workspace_id,
              model_namespace: 'User',
              source_value: User.second.id,
              model_config: 'UserConfiguration',
              marker_id: 'User^3^'
            }
          ]
        }
      }
    end

    context 'when skip_dependency is true' do
      it 'skips markers with skip_dependency set to true' do
        result = worker.send(:build_dependencies_list, record)
        # Should include first marker (skip_dependency: false) and third marker (skip_dependency not set)
        # Should exclude second marker (skip_dependency: true)
        expect(result.length).to eq(2)
        expect(result.map { |dep| dep[:marker_id] }).to contain_exactly('User^1^', 'User^3^')
        expect(result.map { |dep| dep[:marker_id] }).not_to include('User^2^')
      end
    end

    context 'when skip_dependency is false' do
      it 'includes markers with skip_dependency set to false' do
        result = worker.send(:build_dependencies_list, record)
        expect(result.any? { |dep| dep[:marker_id] == 'User^1^' }).to be_truthy
      end
    end

    context 'when skip_dependency is not set' do
      it 'includes markers when skip_dependency is not present' do
        result = worker.send(:build_dependencies_list, record)
        expect(result.any? { |dep| dep[:marker_id] == 'User^3^' }).to be_truthy
      end
    end

    context 'when marker_type is not 0' do
      it 'skips markers with marker_type not equal to 0' do
        record[:sandbox_data][:api_markers] << {
          marker_type: 1,
          skip_dependency: false,
          workspace_id: workspace_id,
          model_namespace: 'User',
          source_value: User.second.id,
          model_config: 'UserConfiguration',
          marker_id: 'User^4^'
        }
        result = worker.send(:build_dependencies_list, record)
        expect(result.map { |dep| dep[:marker_id] }).not_to include('User^4^')
      end
    end
  end

  describe '#build_dependency_hash' do
    context 'when dependencies are present' do
      it 'returns the correct dependency hash' do
        result = described_class.new.safe_send(:build_dependency_hash, [2, 3], @args[:configuration_id])
        expected_result = [
          { configuration_id: @args[:configuration_id], dependent_configuration_id: 2, account_id: account.id },
          { configuration_id: @args[:configuration_id], dependent_configuration_id: 3, account_id: account.id }
        ]
        expect(result).to eq(expected_result)
      end
    end

    context 'when dependencies are empty' do
      it 'returns an empty array' do
        result = described_class.new.safe_send(:build_dependency_hash, [], @args[:configuration_id])
        expect(result).to eq([])
      end
    end

    context 'when dependencies contain nil values' do
      it 'returns the dependency hash with nil dependent_configuration_id' do
        result = described_class.new.safe_send(:build_dependency_hash, [nil], @args[:configuration_id])
        expect(result).to eq([])
      end
    end
  end

  describe '#bulk_save_dependencies' do
    before_all do
      @dependency_hash = [
        { configuration_id: @args[:configuration_id], dependent_configuration_id: 2, account_id: account.id },
        { configuration_id: @args[:configuration_id], dependent_configuration_id: 3, account_id: account.id }
      ]
    end

    context 'when dependencies are present' do
      it 'saves the dependencies in single batch' do
        expect(InstanceManagement::InstanceConfigurationDependency).to receive(:import).with(@dependency_hash, on_duplicate_key_ignore: true, transaction: false).and_return(double(num_inserts: 1)).once
        described_class.new.safe_send(:bulk_save_dependencies, @dependency_hash)
      end

      it 'saves the dependencies in multiple batch' do
        stub_const('InstanceManagement::Helper::StoreDependenciesUtil::DEPENDENCIES_BULK_SAVE_BATCH', 1)
        expect(InstanceManagement::InstanceConfigurationDependency).to receive(:import).with([@dependency_hash.first], on_duplicate_key_ignore: true, transaction: false).and_return(double(num_inserts: 1)).once
        expect(InstanceManagement::InstanceConfigurationDependency).to receive(:import).with([@dependency_hash.last], on_duplicate_key_ignore: true, transaction: false).and_return(double(num_inserts: 1)).once
        described_class.new.safe_send(:bulk_save_dependencies, @dependency_hash)
      end
    end

    context 'when dependencies are empty' do
      it 'does not attempt to save any dependencies' do
        expect(InstanceManagement::InstanceConfigurationDependency).not_to receive(:import)
        described_class.new.safe_send(:bulk_save_dependencies, [])
      end
    end

    context 'when an error occurs during bulk save' do
      it 'logs an error message' do
        allow(InstanceManagement::InstanceConfigurationDependency).to receive(:import).and_raise(StandardError.new('Bulk save error'))
        expect(Rails.logger).to receive(:error).with(/Error occurred during bulk save dependencies: Bulk save error/)
        expect { described_class.new.safe_send(:bulk_save_dependencies, @dependency_hash) }.to raise_error(StandardError, 'Bulk save error')
      end

      it 'saves partial records when some record validations are failing' do
        expect(InstanceManagement::InstanceConfigurationDependency).to receive(:import).and_return(double(num_inserts: 1)).once
        expect(Rails.logger).to receive(:info).with('Total records inserted: 1')
        expect(Rails.logger).to receive(:info).with('Total failed records: 1')
        described_class.new.safe_send(:bulk_save_dependencies, @dependency_hash)
      end
    end

    context 'when dependencies exceed batch size' do
      it 'saves the dependencies in multiple batches and verify execution' do
        large_dependencies_hash = Array.new(InstanceManagement::StoreDependenciesWorker::DEPENDENCIES_BULK_SAVE_BATCH + 1) do |i|
          { configuration_id: @args[:configuration_id], dependent_configuration_id: i, account_id: account.id }
        end
        expect(InstanceManagement::InstanceConfigurationDependency).to receive(:import).and_return(double(num_inserts: 1)).twice
        described_class.new.safe_send(:bulk_save_dependencies, large_dependencies_hash)
      end
    end
  end

  describe '#transaction_options' do
    it 'returns isolation level and requires_new for non-test environments' do
      allow(Rails).to receive(:env).and_return(ActiveSupport::StringInquirer.new('development'))

      result = described_class.new.safe_send(:transaction_options)

      expect(result).to eq({ isolation: :read_committed, requires_new: true })
    end

    it 'returns only requires_new for test environment' do
      allow(Rails).to receive(:env).and_return(ActiveSupport::StringInquirer.new('test'))

      result = described_class.new.safe_send(:transaction_options)

      expect(result).to eq({ requires_new: true })
    end
  end

  describe '#instance_config_by_entity_id' do
    context 'when workspace_api_name is present' do
      it 'returns the instance configuration' do
        workspace = Account.current.workspaces.first
        allow(Account.current).to receive(:all_ws_from_cache_by_display_id).and_return({ workspace.display_id => workspace })
        dependency_hash = { module_type: 'UserConfiguration', entity_type: 'User', entity_id: @user_config1.entity_id, workspace_id: workspace.display_id }
        allow(Account.current.instance_configurations).to receive(:find_by).with(dependency_hash.except(:workspace_id).merge({ workspace_api_name: workspace.api_name })).and_return(@user_config1)
        result = described_class.new.safe_send(:instance_config_by_entity_id, dependency_hash.with_indifferent_access)
        expect(result).to eq(@user_config1)
      end
    end

    context 'when workspace_api_name is not present' do
      it 'returns the instance configuration without workspace_api_name' do
        global_workspace = Account.current.global_workspace_from_cache
        allow(Account.current).to receive(:all_ws_from_cache_by_display_id).and_return({ global_workspace.display_id => global_workspace })
        dependency_hash = { module_type: 'UserConfiguration', entity_type: 'User', entity_id: @user_config1.entity_id }
        allow(Account.current.instance_configurations).to receive(:find_by).with(dependency_hash.except(:workspace_id).merge({ workspace_api_name: 'global' })).and_return(@user_config1)

        result = described_class.new.safe_send(:instance_config_by_entity_id, dependency_hash.with_indifferent_access)
        expect(result).to eq(@user_config1)
      end
    end

    context 'when instance configuration is not found' do
      it 'returns nil' do
        allow(Account.current).to receive(:all_ws_from_cache_by_display_id).and_return({})
        allow(Account.current.instance_configurations).to receive(:find_by).and_return(nil)
        dependency_hash = { module_type: 'UserConfiguration', entity_type: 'User', entity_id: 1 }
        result = described_class.new.safe_send(:instance_config_by_entity_id, dependency_hash)
        expect(result).to be_nil
      end
    end
  end

  describe '#populate_dependent_configuration' do
    let(:worker) { described_class.new }
    let(:dependency) do
      {
        entity_type: 'User',
        entity_id: User.second.id,
        module_type: 'UserConfiguration',
        workspace_id: Account.current.global_workspace_from_cache.display_id
      }.with_indifferent_access
    end

    context 'when service module is found and is remote' do
      let(:service_module) { InstanceServiceModuleMapping.new(module_config_name: 'UserConfiguration', module_name: 'UserConfiguration', instance_service: @service_rec) }

      before do
        allow(InstanceServiceModuleMapping).to receive(:live_modules).and_return(InstanceServiceModuleMapping)
        allow(InstanceServiceModuleMapping).to receive(:find_by).with(module_config_name: 'UserConfiguration').and_return(service_module)
        allow(@service_rec).to receive(:is_remote?).and_return(true)
        allow(worker).to receive(:handle_remote_service_module).with(service_module, dependency).and_return(@user_config1)
      end

      it 'calls handle_remote_service_module and returns the result' do
        expect(worker).to receive(:handle_remote_service_module).with(service_module, dependency)
        result = worker.send(:populate_dependent_configuration, dependency)
        expect(result).to eq(@user_config1)
      end

      it 'does not call handle_local_service_module' do
        expect(worker).not_to receive(:handle_local_service_module)
        worker.send(:populate_dependent_configuration, dependency)
      end
    end

    context 'when service module is found and is not remote' do
      let(:service_module) { InstanceServiceModuleMapping.new(module_config_name: 'UserConfiguration', module_name: 'UserConfiguration', instance_service: @service_rec) }

      before do
        allow(InstanceServiceModuleMapping).to receive(:live_modules).and_return(InstanceServiceModuleMapping)
        allow(InstanceServiceModuleMapping).to receive(:find_by).with(module_config_name: 'UserConfiguration').and_return(service_module)
        allow(@service_rec).to receive(:is_remote?).and_return(false)
        allow(worker).to receive(:handle_local_service_module).with(dependency).and_return(@user_config1)
      end

      it 'calls handle_local_service_module and returns the result' do
        expect(worker).to receive(:handle_local_service_module).with(dependency)
        result = worker.send(:populate_dependent_configuration, dependency)
        expect(result).to eq(@user_config1)
      end

      it 'does not call handle_remote_service_module' do
        expect(worker).not_to receive(:handle_remote_service_module)
        worker.send(:populate_dependent_configuration, dependency)
      end
    end

    context 'when service module is not found' do
      before do
        allow(InstanceServiceModuleMapping).to receive(:live_modules).and_return(InstanceServiceModuleMapping)
        allow(InstanceServiceModuleMapping).to receive(:find_by).with(module_config_name: 'UserConfiguration').and_return(nil)
      end

      it 'logs error and returns nil' do
        expect(Rails.logger).to receive(:error).with('Service module not found for UserConfiguration')
        result = worker.send(:populate_dependent_configuration, dependency)
        expect(result).to be_nil
      end

      it 'does not call handle_remote_service_module' do
        expect(worker).not_to receive(:handle_remote_service_module)
        worker.send(:populate_dependent_configuration, dependency)
      end

      it 'does not call handle_local_service_module' do
        expect(worker).not_to receive(:handle_local_service_module)
        worker.send(:populate_dependent_configuration, dependency)
      end
    end

    context 'when service module is blank' do
      before do
        allow(InstanceServiceModuleMapping).to receive(:live_modules).and_return(InstanceServiceModuleMapping)
        allow(InstanceServiceModuleMapping).to receive(:find_by).with(module_config_name: 'UserConfiguration').and_return('')
      end

      it 'logs error and returns nil' do
        expect(Rails.logger).to receive(:error).with('Service module not found for UserConfiguration')
        result = worker.send(:populate_dependent_configuration, dependency)
        expect(result).to be_nil
      end
    end

    context 'when error occurs' do
      before do
        allow(InstanceServiceModuleMapping).to receive(:live_modules).and_raise(StandardError.new('Database error'))
      end

      it 'logs error and returns nil' do
        expect(Rails.logger).to receive(:error).with(/Error in populate_dependent_configuration for dependency.*Database error/)
        expect(Rails.logger).to receive(:error).with(String)  # This is the backtrace
        result = worker.send(:populate_dependent_configuration, dependency)
        expect(result).to be_nil
      end
    end
  end

  describe '#store_json_data_dump' do
    let(:worker) { described_class.new }
    let(:unique_file_string) { "#{(Time.now.to_f * 1000).to_i}-#{SecureRandom.hex(4)}" }

    before do
      worker.instance_variable_set(:@unique_file_string, unique_file_string)
    end

    context 'when flow_type is not CLONE_TYPE' do
      it 'returns early without processing' do
        meta = { flow_type: 'not_clone', config_set_id: @config_set.id }
        expect(InstanceManagement::ConfigSet).not_to receive(:find_by)
        expect(worker).not_to receive(:compress_and_store_dump)

        worker.send(:store_json_data_dump, meta)
      end
    end

    context 'when config_set_id is blank' do
      it 'returns early without processing' do
        meta = { flow_type: described_class::CLONE_TYPE, config_set_id: nil }
        expect(InstanceManagement::ConfigSet).not_to receive(:find_by)
        expect(worker).not_to receive(:compress_and_store_dump)

        worker.send(:store_json_data_dump, meta)
      end
    end

    context 'when config set is not found' do
      it 'logs an error and returns without processing' do
        meta = { flow_type: described_class::CLONE_TYPE, config_set_id: 999 }
        allow(InstanceManagement::ConfigSet).to receive(:find_by).with(id: 999).and_return(nil)
        expect(Rails.logger).to receive(:error).with('StoreDependenciesWorker: ConfigSet not found for config_set_id=999')
        expect(worker).not_to receive(:compress_and_store_dump)

        worker.send(:store_json_data_dump, meta)
      end
    end

    context 'when all conditions are met' do
      let(:meta) { { flow_type: described_class::CLONE_TYPE, config_set_id: @config_set.id } }

      before do
        allow(InstanceManagement::ConfigSet).to receive(:find_by).with(id: @config_set.id).and_return(@config_set)
      end

      it 'calls compress_and_store_dump with correct parameters' do
        expect(worker).to receive(:compress_and_store_dump).with(@config_set, unique_file_string)
        worker.send(:store_json_data_dump, meta)
      end
    end
  end

  describe '#handle_local_service_module' do
    let(:worker) { described_class.new }
    let(:user) { User.second }
    let(:workspace) { Account.current.workspaces.first }
    let(:dependency) do
      {
        entity_type: 'User',
        entity_id: user.id,
        module_type: 'UserConfiguration',
        workspace_id: workspace.display_id
      }.with_indifferent_access
    end

    context 'when entity is found' do
      let(:relation) { double('ActiveRecord::Relation', limit: double(first: user)) }

      before do
        allow(User).to receive(:where).with('id' => user.id).and_return(relation)
        allow(user).to receive(:workspace_id).and_return(workspace.display_id)
        allow(Account.current.workspaces).to receive(:find_by).with(display_id: workspace.display_id).and_return(workspace)
        allow(workspace).to receive(:archived?).and_return(false)
        allow(worker).to receive(:populate_entity_config).with(user).and_return(@user_config1)
      end

      it 'returns the configuration when entity is found and workspace is valid' do
        expect(Rails.logger).to receive(:info).with("Populating config for User :: #{user.id}")
        result = worker.send(:handle_local_service_module, dependency)
        expect(result).to eq(@user_config1)
      end

      it 'calls populate_entity_config on the entity' do
        expect(worker).to receive(:populate_entity_config).with(user)
        worker.send(:handle_local_service_module, dependency)
      end
    end

    context 'when entity is not found' do
      let(:relation) { double('ActiveRecord::Relation', limit: double(first: nil)) }

      before do
        allow(User).to receive(:where).with('id' => 999).and_return(relation)
      end

      it 'logs an error and returns nil' do
        invalid_dependency = dependency.merge(entity_id: 999)
        expect(Rails.logger).to receive(:error).with(/Entity data not found for/)
        result = worker.send(:handle_local_service_module, invalid_dependency)
        expect(result).to be_nil
      end
    end

    context 'when workspace is archived' do
      let(:archived_workspace) { Account.current.workspaces.first }
      let(:relation) { double('ActiveRecord::Relation', limit: double(first: user)) }

      before do
        allow(User).to receive(:where).with('id' => user.id).and_return(relation)
        allow(user).to receive(:workspace_id).and_return(archived_workspace.display_id)
        allow(Account.current.workspaces).to receive(:find_by).with(display_id: archived_workspace.display_id).and_return(archived_workspace)
        allow(archived_workspace).to receive(:archived?).and_return(true)
      end

      it 'returns nil when workspace is archived' do
        result = worker.send(:handle_local_service_module, dependency)
        expect(result).to be_nil
      end
    end
  end

  describe '#fetch_instance_config_from_sdk' do
    let(:worker) { described_class.new }
    let(:service_module) { InstanceServiceModuleMapping.new(module_config_name: 'UserConfiguration', module_name: 'UserConfiguration', instance_service: @service_rec) }
    let(:user) { User.second }
    let(:dependency) do
      {
        entity_type: 'User',
        entity_id: user.id,
        module_type: 'UserConfiguration',
        workspace_id: Account.current.global_workspace_from_cache.display_id
      }.with_indifferent_access
    end
    let(:params_data) { { account_id: Account.current.id, entity_id: user.id, module_type: 'UserConfiguration' } }

    before do
      allow(worker).to receive(:sdk_params_body).with(dependency).and_return(params_data)
    end

    context 'when SDK response is successful (200)' do
      let(:success_response) do
        {
          code: 200,
          body: {
            account_id: Account.current.id,
            model_id: user.id,
            model_namespace: 'User',
            model_config: 'UserConfiguration',
            entity_api_name: user.api_name
          }
        }
      end

      before do
        allow(@service_rec).to receive(:fetch_instance_config_data).with(params_data).and_return(success_response)
      end

      it 'returns the response body' do
        expect(Rails.logger).to receive(:info).with("Instance config data response: #{success_response[:body]} :: 200")
        result = worker.send(:fetch_instance_config_from_sdk, service_module, dependency)
        expect(result).to eq(success_response[:body])
      end

      it 'calls sdk_params_body with the dependency' do
        expect(worker).to receive(:sdk_params_body).with(dependency)
        worker.send(:fetch_instance_config_from_sdk, service_module, dependency)
      end

      it 'calls fetch_instance_config_data on the instance service' do
        expect(@service_rec).to receive(:fetch_instance_config_data).with(params_data)
        worker.send(:fetch_instance_config_from_sdk, service_module, dependency)
      end
    end

    context 'when SDK response has client error (4xx)' do
      let(:client_error_response) do
        {
          code: 404,
          body: { error: 'Not found' }
        }
      end

      before do
        allow(@service_rec).to receive(:fetch_instance_config_data).with(params_data).and_return(client_error_response)
      end

      it 'logs error and returns nil' do
        expect(Rails.logger).to receive(:info).with("Instance config data response: #{client_error_response[:body]} :: 404")
        expect(Rails.logger).to receive(:error).with('Error while fetching instance configuration data from SDK : 404')
        result = worker.send(:fetch_instance_config_from_sdk, service_module, dependency)
        expect(result).to be_nil
      end

      it 'does not raise an error' do
        expect { worker.send(:fetch_instance_config_from_sdk, service_module, dependency) }.not_to raise_error
      end
    end

    context 'when SDK response has server error (5xx)' do
      let(:server_error_response) do
        {
          code: 500,
          body: { error: 'Internal server error' }
        }
      end

      before do
        allow(@service_rec).to receive(:fetch_instance_config_data).with(params_data).and_return(server_error_response)
      end

      it 'logs error and raises an error' do
        expect(Rails.logger).to receive(:info).with("Instance config data response: #{server_error_response[:body]} :: 500")
        expect(Rails.logger).to receive(:error).with('Error while fetching instance configuration data from SDK : 500')
        expect { worker.send(:fetch_instance_config_from_sdk, service_module, dependency) }.to raise_error('Error while fetching instance configuration data from SDK : 500')
      end
    end
  end

  describe '#process_record' do
    let(:worker) { described_class.new }
    let(:meta) { { config_set_id: 1, service_id: 2, flow_type: nil } }
    let(:record) { { model_data: {}, sandbox_data: {}, primary_data: { workspace_id: 1 } } }

    it 'logs error messages when an exception is raised' do
      allow(worker).to receive(:setup_instance_variables).and_raise(StandardError.new('test error'))
      expect(Rails.logger).to receive(:error).with(/Error while processing record/)
      expect(Rails.logger).to receive(:error).with('Store Dependencies worker :: Error message :: test error')
      expect(Rails.logger).to receive(:error).with(/Store Dependencies worker :: Error backtrace ::/)
      expect(Rails.logger).to receive(:info).with(/Cloning activities running/)
      worker.send(:process_record, record, meta)
    end
  end

  describe '#handle_remote_service_module' do
    let(:worker) { described_class.new }
    let(:service_module) { InstanceServiceModuleMapping.new(module_config_name: 'UserConfiguration', module_name: 'UserConfiguration', instance_service: @service_rec) }
    let(:user) { User.second }
    let(:dependency) { { entity_type: 'User', entity_id: user.id, module_type: 'UserConfiguration', workspace_id: Account.current.global_workspace_from_cache.display_id }.with_indifferent_access }
    let(:inst_config_data) { { 'account_id' => Account.current.id, 'model_id' => user.id, 'model_config' => 'UserConfiguration', 'model_namespace' => 'User' } }

    before do
      allow(worker).to receive(:save_instance_configuration).and_return(@user_config1)
    end

    it 'logs and returns nil if fetch_instance_config_from_sdk returns nil' do
      allow(worker).to receive(:fetch_instance_config_from_sdk).with(service_module, dependency).and_return(nil)
      expect(Rails.logger).to receive(:error).with(/Instance configuration not found in sdk/)
      expect(worker.send(:handle_remote_service_module, service_module, dependency)).to be_nil
    end

    it 'logs and returns nil if required keys are missing' do
      allow(worker).to receive(:fetch_instance_config_from_sdk).with(service_module, dependency).and_return({ 'account_id' => Account.current.id })
      expect(Rails.logger).to receive(:error).with(/required keys missing/)
      expect(worker.send(:handle_remote_service_module, service_module, dependency)).to be_nil
    end

    it 'calls save_instance_configuration and triggers ComputeDependenciesWorker if module_type is in MODULES_FOR_DEPENDENCY_CALCULATION' do
      allow(worker).to receive(:fetch_instance_config_from_sdk).with(service_module, dependency).and_return(inst_config_data)
      stub_const('InstanceManagement::StoreDependenciesWorker::MODULES_FOR_DEPENDENCY_CALCULATION', { 'UserConfiguration' => true })
      compute_worker = class_double('InstanceManagement::ComputeDependenciesWorker').as_stubbed_const
      expect(compute_worker).to receive(:new).and_return(double(perform: true))
      expect(worker).to receive(:save_instance_configuration).with(inst_config_data.with_indifferent_access).and_return(@user_config1)
      expect(worker.send(:handle_remote_service_module, service_module, dependency)).to eq(@user_config1)
    end

    it 'does not trigger ComputeDependenciesWorker if module_type is not in MODULES_FOR_DEPENDENCY_CALCULATION' do
      allow(worker).to receive(:fetch_instance_config_from_sdk).with(service_module, dependency).and_return(inst_config_data)
      stub_const('InstanceManagement::StoreDependenciesWorker::MODULES_FOR_DEPENDENCY_CALCULATION', { })
      expect(InstanceManagement::ComputeDependenciesWorker).not_to receive(:new)
      expect(worker).to receive(:save_instance_configuration).with(inst_config_data.with_indifferent_access).and_return(@user_config1)
      expect(worker.send(:handle_remote_service_module, service_module, dependency)).to eq(@user_config1)
    end
  end

  describe '#log_and_return_nil' do
    let(:worker) { described_class.new }
    it 'logs the message and returns nil' do
      expect(Rails.logger).to receive(:error).with('test log message')
      expect(worker.send(:log_and_return_nil, 'test log message')).to be_nil
    end
  end

  describe '#perform ensure block' do
    let(:worker) { described_class.new }

    it 'ensures ActsAsTenant.current_tenant is set to nil and store_json_data_dump is called' do
      # Lines 30, 34: ensure block
      args = @args.dup
      args[:additional_meta][:flow_type] = 'clone'

      allow(worker).to receive(:setup_tenant_context).and_return(true)
      allow(worker).to receive(:process_record).and_raise(StandardError.new('test error'))
      expect(worker).to receive(:store_json_data_dump).with(args[:additional_meta])
      expect(ActsAsTenant).to receive(:current_tenant=).with(nil)

      expect { worker.perform(args) }.not_to raise_error
    end

    it 'calls store_json_data_dump even when no error occurs' do
      # Line 34: store_json_data_dump in ensure
      args = @args.dup
      args[:additional_meta][:flow_type] = 'clone'

      allow(worker).to receive(:setup_tenant_context).and_return(true)
      allow(worker).to receive(:process_record)
      expect(worker).to receive(:store_json_data_dump).with(args[:additional_meta])
      expect(ActsAsTenant).to receive(:current_tenant=).with(nil)

      worker.perform(args)
    end
  end

  describe '#process_record workspace handling' do
    let(:worker) { described_class.new }
    let(:workspace) { Account.current.workspaces.first }
    let(:meta) { { config_set_id: @config_set.id, service_id: @service_rec.id, flow_type: nil } }

    it 'makes workspace current when workspace is found' do
      # Line 64: workspace.make_current
      record = sample_dependency_params
      record[:primary_data][:workspace_id] = workspace.display_id

      allow(worker).to receive(:setup_instance_variables)
      allow(worker).to receive(:resolve_markers_in_record)
      allow(worker).to receive(:find_instance_config).and_return(@department_config)
      allow(worker).to receive(:process_dependencies)
      allow(worker).to receive(:can_process_clone_data?).and_return(false)
      allow(worker).to receive(:clone?).and_return(false)

      # Mock the workspace lookup call that the actual code uses
      allow(Account.current.workspaces).to receive(:visible_include_global).and_return(Account.current.workspaces)
      allow(Account.current.workspaces).to receive(:find_by).with(display_id: workspace.display_id).and_return(workspace)
      expect(workspace).to receive(:make_current)

      worker.send(:process_record, record, meta)
    end

    it 'returns early when workspace is blank (line 64 coverage)' do
      # Line 64: return if workspace.blank?
      record = sample_dependency_params
      record[:primary_data][:workspace_id] = 'non_existent_workspace_id'

      allow(worker).to receive(:setup_instance_variables)

      # Mock workspace lookup to return nil (blank)
      allow(Account.current.workspaces).to receive(:visible_include_global).and_return(Account.current.workspaces)
      allow(Account.current.workspaces).to receive(:find_by).with(display_id: 'non_existent_workspace_id').and_return(nil)

      # These methods should NOT be called because of early return
      expect(worker).not_to receive(:resolve_markers_in_record)
      expect(worker).not_to receive(:find_instance_config)
      expect(worker).not_to receive(:process_dependencies)

      # Allow logging to pass through
      allow(Rails.logger).to receive(:info)
      expect(Rails.logger).to receive(:info).with(/Cloning activities running/)
      expect(worker).to receive(:post_clone_activities) if meta[:flow_type] == 'clone'

      worker.send(:process_record, record, meta)
    end
  end

  describe '#process_record parent configuration handling' do
    let(:worker) { described_class.new }
    let(:workspace) { Account.current.workspaces.first }
    let(:meta) { { config_set_id: @config_set.id, service_id: @service_rec.id, flow_type: nil } }

    it 'logs error when parent configuration is blank (lines 72-73 coverage)' do
      # Line 72: if @parent_inst_config.blank?
      # Line 73: Rails.logger.error("Parent configuration not found for #{record[:primary_data]}")
      record = sample_dependency_params

      allow(worker).to receive(:setup_instance_variables)
      allow(worker).to receive(:resolve_markers_in_record)
      allow(worker).to receive(:can_process_clone_data?).and_return(false)
      allow(worker).to receive(:clone?).and_return(false)

      # Mock workspace lookup to succeed
      allow(Account.current.workspaces).to receive(:visible_include_global).and_return(Account.current.workspaces)
      allow(Account.current.workspaces).to receive(:find_by).and_return(workspace)
      allow(workspace).to receive(:make_current)

      # Mock find_instance_config to return nil (blank)
      allow(worker).to receive(:find_instance_config).and_return(nil)

      # Allow other log messages to pass through
      allow(Rails.logger).to receive(:info)

      # Expect the specific error message for line 73
      expect(Rails.logger).to receive(:error).with("Parent configuration not found for #{record[:primary_data]}")

      # These methods should NOT be called because parent config is blank
      expect(worker).not_to receive(:process_dependencies)
      expect(worker).not_to receive(:process_clone_data)

      worker.send(:process_record, record, meta)
    end
  end

  describe '#process_record dependencies and clone logic' do
    let(:worker) { described_class.new }
    let(:meta) { { config_set_id: @config_set.id, service_id: @service_rec.id, flow_type: 'clone' } }

    context 'when event_time_ms check passes' do
      it 'calls process_dependencies' do
        # Line 72: process_dependencies call
        record = sample_dependency_params
        record[:event_timestamp] = (Time.now.to_f * 1000).to_i

        allow(worker).to receive(:setup_instance_variables)
        allow(worker).to receive(:resolve_markers_in_record)

        parent_config = @department_config
        parent_config.event_time_ms = (Time.now.to_f * 1000 - 1000).to_i  # earlier timestamp
        allow(worker).to receive(:find_instance_config).and_return(parent_config)
        allow(worker).to receive(:can_process_clone_data?).and_return(false)
        allow(worker).to receive(:clone?).and_return(false)

        expect(worker).to receive(:process_dependencies).with(record)

        worker.send(:process_record, record, meta)
      end
    end

    context 'when event_time_ms check fails' do
      it 'skips process_dependencies and logs message' do
        # Line 73: else branch for event_time_ms check
        record = sample_dependency_params
        record[:event_timestamp] = (Time.now.to_f * 1000 - 2000).to_i  # older timestamp

        allow(worker).to receive(:setup_instance_variables)
        allow(worker).to receive(:resolve_markers_in_record)

        parent_config = @department_config
        parent_config.event_time_ms = (Time.now.to_f * 1000).to_i  # newer timestamp
        allow(worker).to receive(:find_instance_config).and_return(parent_config)
        allow(worker).to receive(:can_process_clone_data?).and_return(false)
        allow(worker).to receive(:clone?).and_return(false)

        # Mock workspace lookup to prevent early return
        workspace = Account.current.workspaces.first
        allow(Account.current.workspaces).to receive(:visible_include_global).and_return(Account.current.workspaces)
        allow(Account.current.workspaces).to receive(:find_by).and_return(workspace)
        allow(workspace).to receive(:make_current)

        # Allow the earlier log messages to pass through
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Skipping instance config dependency population/)
        expect(worker).not_to receive(:process_dependencies)

        worker.send(:process_record, record, meta)
      end
    end

    context 'when can_process_clone_data? returns true' do
      it 'calls process_clone_data' do
        # Line 77: process_clone_data call
        record = sample_dependency_params

        allow(worker).to receive(:setup_instance_variables)
        allow(worker).to receive(:resolve_markers_in_record)
        allow(worker).to receive(:find_instance_config).and_return(@department_config)
        allow(worker).to receive(:process_dependencies)
        allow(worker).to receive(:can_process_clone_data?).and_return(true)
        allow(worker).to receive(:clone?).and_return(false)

        expect(worker).to receive(:process_clone_data)

        worker.send(:process_record, record, meta)
      end
    end

    context 'when clone? returns true' do
      it 'calls post_clone_activities' do
        # Line 78: post_clone_activities call
        record = sample_dependency_params

        allow(worker).to receive(:setup_instance_variables)
        allow(worker).to receive(:resolve_markers_in_record)
        allow(worker).to receive(:find_instance_config).and_return(@department_config)
        allow(worker).to receive(:process_dependencies)
        allow(worker).to receive(:can_process_clone_data?).and_return(false)
        allow(worker).to receive(:clone?).and_return(true)

        # Mock workspace lookup to prevent early return
        workspace = Account.current.workspaces.first
        allow(Account.current.workspaces).to receive(:visible_include_global).and_return(Account.current.workspaces)
        allow(Account.current.workspaces).to receive(:find_by).and_return(workspace)
        allow(workspace).to receive(:make_current)

        # Allow the earlier log messages to pass through
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Cloning activities running/)
        expect(worker).to receive(:post_clone_activities)

        worker.send(:process_record, record, meta)
      end
    end
  end

  describe '#fetch_dependencies_ids with populate_dependent_configuration' do
    let(:worker) { described_class.new }

    it 'calls populate_dependent_configuration when instance_config_by_entity_id returns nil' do
      # Line 120: populate_dependent_configuration call
      dependencies = [{ entity_type: 'User', entity_id: 1, module_type: 'UserConfiguration' }]

      allow(worker).to receive(:instance_config_by_entity_id).and_return(nil)
      expect(worker).to receive(:populate_dependent_configuration).with(dependencies.first).and_return(@user_config1)

      result = worker.send(:fetch_dependencies_ids, dependencies)
      expect(result).to eq([@user_config1.id])
    end
  end

  describe '#process_clone_data' do
    let(:worker) { described_class.new }
    let(:unique_file_string) { "#{(Time.now.to_f * 1000).to_i}-#{SecureRandom.hex(4)}" }

    before do
      worker.instance_variable_set(:@parent_inst_config, @department_config)
      worker.instance_variable_set(:@config_set_id, @config_set.id)
      worker.instance_variable_set(:@sandbox_payload, { test: 'data' })
      worker.instance_variable_set(:@unique_file_string, unique_file_string)
      worker.instance_variable_set(:@config_set_item_ids, [])
    end

    it 'processes clone data by finding config set item and storing resolved data' do
      # Lines 194-203: process_clone_data method
      config_set_item = @config_set_item
      marker_processor = instance_double('InstanceManagement::Modules::Utils::MarkerProcessor')

      expect(worker).to receive(:find_or_initialize_config_set_item).with(@department_config, @config_set.id).and_return(config_set_item)
      expect(InstanceManagement::Modules::Utils::MarkerProcessor).to receive(:new).and_return(marker_processor)
      expect(marker_processor).to receive(:update_marker_api_names).with([{ test: 'data' }])
      expect(worker).to receive(:store_resolved_model_data).with(config_set_item, { test: 'data' })

      worker.send(:process_clone_data)
    end

    it 'calls store_module_data_local with correct parameters' do
      # Testing store_resolved_model_data method
      config_set_item = @config_set_item
      final_data = { test: 'resolved_data' }

      expect(Rails.logger).to receive(:info).with("Storing resolved clone data. config_set_item=#{config_set_item.id}, data=#{final_data}")
      expect(worker).to receive(:store_module_data_local).with(config_set_item, final_data, true, unique_file_string)

      worker.send(:store_resolved_model_data, config_set_item, final_data)
    end
  end

  describe '#check_and_update_completion' do
    let(:worker) { described_class.new }
    let(:account_id) { Account.current.id }
    let(:config_set_id) { @config_set.id }
    let(:service_id) { @service_rec.id }

    before do
      @config_set.update!(additional_data: {
        'microservices_meta' => {
          service_id.to_s => { 'status' => InstanceManagement::InternalInstanceConfig::Constants::STATUS[:DATA_EXPORTED].to_s }
        }
      })
    end

    context 'when processed count does not equal total count' do
      it 'does not update status' do
        allow(worker).to receive(:get_total_data_published_count).with(account_id, config_set_id, service_id).and_return(10)
        allow(worker).to receive(:get_processed_data_count).with(account_id, config_set_id, service_id).and_return(5)

        expect(MicroserviceFlowService).not_to receive(:update_microservice_status)

        worker.send(:check_and_update_completion, account_id, config_set_id, service_id)
      end
    end

    context 'when total count is zero' do
      it 'does not update status' do
        allow(worker).to receive(:get_total_data_published_count).with(account_id, config_set_id, service_id).and_return(0)

        expect(MicroserviceFlowService).not_to receive(:update_microservice_status)

        worker.send(:check_and_update_completion, account_id, config_set_id, service_id)
      end
    end

    context 'when config set is not found' do
      it 'logs error and returns early' do
        allow(worker).to receive(:get_total_data_published_count).with(account_id, 999, service_id).and_return(10)
        allow(worker).to receive(:get_processed_data_count).with(account_id, 999, service_id).and_return(10)

        expect(Rails.logger).to receive(:error).with('StoreDependenciesWorker: ConfigSet not found for config_set_id=999')
        expect(MicroserviceFlowService).not_to receive(:update_microservice_status)

        worker.send(:check_and_update_completion, account_id, 999, service_id)
      end
    end

    context 'when microservice entry is not present' do
      it 'does not update status' do
        @config_set.update!(additional_data: { 'microservices_meta' => {} })

        allow(worker).to receive(:get_total_data_published_count).with(account_id, config_set_id, service_id).and_return(10)
        allow(worker).to receive(:get_processed_data_count).with(account_id, config_set_id, service_id).and_return(10)

        expect(MicroserviceFlowService).not_to receive(:update_microservice_status)

        worker.send(:check_and_update_completion, account_id, config_set_id, service_id)
      end
    end

    context 'when microservice status is not DATA_EXPORTED or DATA_EXPORT_STARTED' do
      it 'does not update status' do
        @config_set.update!(additional_data: {
          'microservices_meta' => {
            service_id.to_s => { 'status' => 'SOME_OTHER_STATUS' }
          }
        })

        allow(worker).to receive(:get_total_data_published_count).with(account_id, config_set_id, service_id).and_return(10)
        allow(worker).to receive(:get_processed_data_count).with(account_id, config_set_id, service_id).and_return(10)

        expect(MicroserviceFlowService).not_to receive(:update_microservice_status)

        worker.send(:check_and_update_completion, account_id, config_set_id, service_id)
      end
    end
  end

  describe '#post_clone_activities' do
    let(:worker) { described_class.new }

    before do
      worker.instance_variable_set(:@account_id, Account.current.id)
      worker.instance_variable_set(:@config_set_id, @config_set.id)
      worker.instance_variable_set(:@service_id, @service_rec.id)
    end

    it 'calls all required redis operations and completion check' do
      expect(worker).to receive(:incr_redis_processed_data_count).with(Account.current.id, @config_set.id, @service_rec.id)
      expect(worker).to receive(:update_redis_last_activity_time).with(Account.current.id, @config_set.id, @service_rec.id, described_class::CLONE_TYPES[:CONFIGURATION_DATA])
      expect(worker).to receive(:check_and_update_completion).with(Account.current.id, @config_set.id, @service_rec.id)

      worker.send(:post_clone_activities)
    end
  end

  describe '#mark_config_set_items_completed_in_bulk' do
    let(:worker) { described_class.new }

    context 'when @config_set_item_ids is blank' do
      it 'returns early without updating when @config_set_item_ids is nil' do
        worker.instance_variable_set(:@config_set_item_ids, nil)

        expect(InstanceManagement::ConfigSetItem).not_to receive(:where)

        result = worker.send(:mark_config_set_items_completed_in_bulk)
        expect(result).to be_nil
      end

      it 'returns early without updating when @config_set_item_ids is empty array' do
        worker.instance_variable_set(:@config_set_item_ids, [])

        expect(InstanceManagement::ConfigSetItem).not_to receive(:where)

        result = worker.send(:mark_config_set_items_completed_in_bulk)
        expect(result).to be_nil
      end
    end
  end

  describe 'uncovered lines coverage' do
    let(:worker) { described_class.new }

    describe '#perform early return when setup_tenant_context fails' do
      it 'returns early when setup_tenant_context returns false (line 30)' do
        args = @args.dup
        allow(worker).to receive(:setup_tenant_context).with(args[:additional_meta]).and_return(false)

        # These methods should NOT be called due to early return
        expect(worker).not_to receive(:process_record)

        worker.perform(args)
      end
    end

    describe '#fetch_dependencies_ids with Workspace entity_type' do
      it 'skips dependencies when entity_type is Workspace (line 120)' do
        dependencies = [
          { entity_type: 'Workspace', entity_id: 1, module_type: 'WorkspaceConfiguration' },
          { entity_type: 'User', entity_id: 1, module_type: 'UserConfiguration' }
        ]

        allow(worker).to receive(:instance_config_by_entity_id).with(dependencies[1]).and_return(@user_config1)

        result = worker.send(:fetch_dependencies_ids, dependencies)
        expect(result).to eq([@user_config1.id])
      end
    end

    describe '#populate_entity_config edge cases' do
      let(:entity_without_populate_config) { double('Entity') }
      let(:entity_with_populate_config) { double('Entity') }
      let(:entity_with_populate_config_but_no_population) { double('Entity') }

      it 'returns early when entity does not respond to populate_config (line 195)' do
        allow(entity_without_populate_config).to receive(:respond_to?).with(:populate_config).and_return(false)

        result = worker.send(:populate_entity_config, entity_without_populate_config)
        expect(result).to be_nil
      end

      it 'sets populate_config to true and calls methods when entity responds (lines 196-198)' do
        allow(entity_with_populate_config).to receive(:respond_to?).with(:populate_config).and_return(true)
        allow(entity_with_populate_config).to receive(:respond_to?).with(:populate_configuration?).and_return(true)
        allow(entity_with_populate_config).to receive(:populate_configuration?).and_return(true)

        expect(entity_with_populate_config).to receive(:populate_config=).with(true)
        expect(entity_with_populate_config).to receive(:populate_configuration)
        expect(entity_with_populate_config).to receive(:configuration).and_return(@user_config1)

        result = worker.send(:populate_entity_config, entity_with_populate_config)
        expect(result).to eq(@user_config1)
      end

      it 'does not call populate_configuration when should_populate_configuration? returns false (line 197)' do
        allow(entity_with_populate_config_but_no_population).to receive(:respond_to?).with(:populate_config).and_return(true)
        allow(entity_with_populate_config_but_no_population).to receive(:respond_to?).with(:populate_configuration?).and_return(false)

        expect(entity_with_populate_config_but_no_population).to receive(:populate_config=).with(true)
        expect(entity_with_populate_config_but_no_population).not_to receive(:populate_configuration)
        expect(entity_with_populate_config_but_no_population).to receive(:configuration).and_return(@user_config1)

        result = worker.send(:populate_entity_config, entity_with_populate_config_but_no_population)
        expect(result).to eq(@user_config1)
      end

      it 'does not call populate_configuration when entity has populate_configuration? but it returns false (line 197)' do
        entity_with_false_population = double('Entity')
        allow(entity_with_false_population).to receive(:respond_to?).with(:populate_config).and_return(true)
        allow(entity_with_false_population).to receive(:respond_to?).with(:populate_configuration?).and_return(true)
        allow(entity_with_false_population).to receive(:populate_configuration?).and_return(false)

        expect(entity_with_false_population).to receive(:populate_config=).with(true)
        expect(entity_with_false_population).not_to receive(:populate_configuration)
        expect(entity_with_false_population).to receive(:configuration).and_return(@user_config1)

        result = worker.send(:populate_entity_config, entity_with_false_population)
        expect(result).to eq(@user_config1)
      end
    end

    describe '#should_populate_configuration?' do
      let(:entity) { double('Entity') }

      it 'returns false when entity does not respond to populate_configuration? (line 202)' do
        allow(entity).to receive(:respond_to?).with(:populate_configuration?).and_return(false)

        result = worker.send(:should_populate_configuration?, entity)
        expect(result).to be_falsey
      end

      it 'returns false when entity responds to populate_configuration? but returns false (line 202)' do
        allow(entity).to receive(:respond_to?).with(:populate_configuration?).and_return(true)
        allow(entity).to receive(:populate_configuration?).and_return(false)

        result = worker.send(:should_populate_configuration?, entity)
        expect(result).to be_falsey
      end

      it 'returns true when entity responds and populate_configuration? returns true (line 202)' do
        allow(entity).to receive(:respond_to?).with(:populate_configuration?).and_return(true)
        allow(entity).to receive(:populate_configuration?).and_return(true)

        result = worker.send(:should_populate_configuration?, entity)
        expect(result).to be_truthy
      end
    end

    describe '#check_and_update_completion successful completion' do
      let(:account_id) { Account.current.id }
      let(:config_set_id) { @config_set.id }
      let(:service_id) { @service_rec.id }

      before do
        @config_set.update!(additional_data: {
          'microservices_meta' => {
            service_id.to_s => { 'status' => InstanceManagement::InternalInstanceConfig::Constants::STATUS[:DATA_EXPORTED] }
          }
        })
      end

      it 'successfully updates microservice status when all conditions are met (lines 253, 255, 256)' do
        allow(worker).to receive(:get_total_data_published_count).with(account_id, config_set_id, service_id).and_return(10)
        allow(worker).to receive(:get_processed_data_count).with(account_id, config_set_id, service_id).and_return(10)

        expect(MicroserviceFlowService).to receive(:update_microservice_status).with({
          config_set: @config_set,
          service_id: service_id,
          new_status: InstanceManagement::InternalInstanceConfig::Constants::STATUS[:DATA_EXPORT_PROCESSED]
        })

        worker.send(:check_and_update_completion, account_id, config_set_id, service_id)
      end

      it 'successfully updates microservice status when status is DATA_EXPORT_STARTED (line 253)' do
        @config_set.update!(additional_data: {
          'microservices_meta' => {
            service_id.to_s => { 'status' => InstanceManagement::InternalInstanceConfig::Constants::STATUS[:DATA_EXPORT_STARTED] }
          }
        })

        allow(worker).to receive(:get_total_data_published_count).with(account_id, config_set_id, service_id).and_return(5)
        allow(worker).to receive(:get_processed_data_count).with(account_id, config_set_id, service_id).and_return(5)

        expect(MicroserviceFlowService).to receive(:update_microservice_status).with({
          config_set: @config_set,
          service_id: service_id,
          new_status: InstanceManagement::InternalInstanceConfig::Constants::STATUS[:DATA_EXPORT_PROCESSED]
        })

        worker.send(:check_and_update_completion, account_id, config_set_id, service_id)
      end
    end
  end
end
