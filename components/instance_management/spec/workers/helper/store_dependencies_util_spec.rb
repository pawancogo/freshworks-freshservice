# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe InstanceManagement::Helper::StoreDependenciesUtil, type: :unit do
  # Create a test class that includes the module
  class StoreDependenciesUtilTestClass
    include InstanceManagement::Helper::StoreDependenciesUtil
    attr_accessor :flow_type, :config_set_id, :parent_inst_config
  end

  let(:test_instance) { StoreDependenciesUtilTestClass.new }

  before_all do
    @account = Account.first.make_current
    @user = User.first.make_current
    @service_rec = InstanceService.find_or_initialize_by(name: 'test_service_util', host_url: 'test_service_util.freshservice.com/instance-management/sdk')
    @service_rec.save!
  end

  after(:all) do
    @service_rec&.destroy
  end

  describe '#build_dependencies_list' do
    context 'when marker_type is 0 and skip_dependency is false' do
      it 'includes the dependency in the list (line 42)' do
        record = {
          sandbox_data: {
            api_markers: [
              {
                marker_type: 0,
                skip_dependency: false,
                workspace_id: nil,
                model_namespace: 'User',
                source_value: 123,
                model_config: 'UserConfiguration',
                marker_id: 'marker_1'
              }
            ]
          }
        }

        result = test_instance.build_dependencies_list(record)

        expect(result).to eq([
          {
            workspace_id: Account.current.global_workspace_from_cache.display_id,
            entity_type: 'User',
            entity_id: 123,
            module_type: 'UserConfiguration',
            marker_id: 'marker_1'
          }
        ])
      end

      it 'includes the dependency when skip_dependency is nil (line 42)' do
        record = {
          sandbox_data: {
            api_markers: [
              {
                marker_type: 0,
                skip_dependency: nil,
                workspace_id: 'workspace_1',
                model_namespace: 'User',
                source_value: 456,
                model_config: 'UserConfiguration',
                marker_id: 'marker_2'
              }
            ]
          }
        }

        result = test_instance.build_dependencies_list(record)

        expect(result).to eq([
          {
            workspace_id: 'workspace_1',
            entity_type: 'User',
            entity_id: 456,
            module_type: 'UserConfiguration',
            marker_id: 'marker_2'
          }
        ])
      end
    end

    context 'when marker_type is not 0' do
      it 'skips the dependency (line 42)' do
        record = {
          sandbox_data: {
            api_markers: [
              {
                marker_type: 1,
                skip_dependency: false,
                workspace_id: nil,
                model_namespace: 'User',
                source_value: 123,
                model_config: 'UserConfiguration',
                marker_id: 'marker_1'
              }
            ]
          }
        }

        result = test_instance.build_dependencies_list(record)

        expect(result).to eq([])
      end
    end

    context 'when skip_dependency is true' do
      it 'skips the dependency (line 42)' do
        record = {
          sandbox_data: {
            api_markers: [
              {
                marker_type: 0,
                skip_dependency: true,
                workspace_id: nil,
                model_namespace: 'User',
                source_value: 123,
                model_config: 'UserConfiguration',
                marker_id: 'marker_1'
              }
            ]
          }
        }

        result = test_instance.build_dependencies_list(record)

        expect(result).to eq([])
      end
    end

    context 'with mixed markers' do
      it 'only includes valid markers' do
        record = {
          sandbox_data: {
            api_markers: [
              {
                marker_type: 0,
                skip_dependency: false,
                workspace_id: nil,
                model_namespace: 'User',
                source_value: 123,
                model_config: 'UserConfiguration',
                marker_id: 'marker_1'
              },
              {
                marker_type: 1,
                skip_dependency: false,
                workspace_id: nil,
                model_namespace: 'Department',
                source_value: 456,
                model_config: 'DepartmentConfiguration',
                marker_id: 'marker_2'
              },
              {
                marker_type: 0,
                skip_dependency: true,
                workspace_id: nil,
                model_namespace: 'Group',
                source_value: 789,
                model_config: 'GroupConfiguration',
                marker_id: 'marker_3'
              },
              {
                marker_type: 0,
                skip_dependency: false,
                workspace_id: 'ws_1',
                model_namespace: 'Agent',
                source_value: 999,
                model_config: 'AgentConfiguration',
                marker_id: 'marker_4'
              }
            ]
          }
        }

        result = test_instance.build_dependencies_list(record)

        expect(result.length).to eq(2)
        expect(result[0][:entity_id]).to eq(123)
        expect(result[1][:entity_id]).to eq(999)
      end
    end

    context 'when filter_conditions is present' do
      it 'includes filter_conditions in the dependency hash (line 52)' do
        filter_conditions = { status: 'active', type: 'user' }
        record = {
          sandbox_data: {
            api_markers: [
              {
                marker_type: 0,
                skip_dependency: false,
                workspace_id: 'workspace_1',
                model_namespace: 'User',
                source_value: 123,
                model_config: 'UserConfiguration',
                marker_id: 'marker_1',
                filter_conditions: filter_conditions
              }
            ]
          }
        }

        result = test_instance.build_dependencies_list(record)

        expect(result).to eq([
          {
            workspace_id: 'workspace_1',
            entity_type: 'User',
            entity_id: 123,
            module_type: 'UserConfiguration',
            marker_id: 'marker_1',
            filter_conditions: filter_conditions
          }
        ])
        expect(result.first[:filter_conditions]).to eq(filter_conditions)
      end

      it 'includes filter_conditions when it is an array (line 52)' do
        filter_conditions = [{ field: 'status', operator: 'equals', value: 'active' }]
        record = {
          sandbox_data: {
            api_markers: [
              {
                marker_type: 0,
                skip_dependency: false,
                workspace_id: 'workspace_1',
                model_namespace: 'User',
                source_value: 123,
                model_config: 'UserConfiguration',
                marker_id: 'marker_1',
                filter_conditions: filter_conditions
              }
            ]
          }
        }

        result = test_instance.build_dependencies_list(record)

        expect(result.first[:filter_conditions]).to eq(filter_conditions)
      end
    end

    context 'when filter_conditions is not present' do
      it 'does not include filter_conditions in the dependency hash (line 52)' do
        record = {
          sandbox_data: {
            api_markers: [
              {
                marker_type: 0,
                skip_dependency: false,
                workspace_id: 'workspace_1',
                model_namespace: 'User',
                source_value: 123,
                model_config: 'UserConfiguration',
                marker_id: 'marker_1'
              }
            ]
          }
        }

        result = test_instance.build_dependencies_list(record)

        expect(result.first).not_to have_key(:filter_conditions)
        expect(result).to eq([
          {
            workspace_id: 'workspace_1',
            entity_type: 'User',
            entity_id: 123,
            module_type: 'UserConfiguration',
            marker_id: 'marker_1'
          }
        ])
      end

      it 'does not include filter_conditions when it is nil (line 52)' do
        record = {
          sandbox_data: {
            api_markers: [
              {
                marker_type: 0,
                skip_dependency: false,
                workspace_id: 'workspace_1',
                model_namespace: 'User',
                source_value: 123,
                model_config: 'UserConfiguration',
                marker_id: 'marker_1',
                filter_conditions: nil
              }
            ]
          }
        }

        result = test_instance.build_dependencies_list(record)

        expect(result.first).not_to have_key(:filter_conditions)
      end

      it 'does not include filter_conditions when it is an empty string (line 52)' do
        record = {
          sandbox_data: {
            api_markers: [
              {
                marker_type: 0,
                skip_dependency: false,
                workspace_id: 'workspace_1',
                model_namespace: 'User',
                source_value: 123,
                model_config: 'UserConfiguration',
                marker_id: 'marker_1',
                filter_conditions: ''
              }
            ]
          }
        }

        result = test_instance.build_dependencies_list(record)

        expect(result.first).not_to have_key(:filter_conditions)
      end

      it 'does not include filter_conditions when it is an empty hash (line 52)' do
        record = {
          sandbox_data: {
            api_markers: [
              {
                marker_type: 0,
                skip_dependency: false,
                workspace_id: 'workspace_1',
                model_namespace: 'User',
                source_value: 123,
                model_config: 'UserConfiguration',
                marker_id: 'marker_1',
                filter_conditions: {}
              }
            ]
          }
        }

        result = test_instance.build_dependencies_list(record)

        expect(result.first).not_to have_key(:filter_conditions)
      end
    end

    context 'when filter_conditions is present in some markers but not others' do
      it 'includes filter_conditions only for markers that have it (line 52)' do
        record = {
          sandbox_data: {
            api_markers: [
              {
                marker_type: 0,
                skip_dependency: false,
                workspace_id: 'workspace_1',
                model_namespace: 'User',
                source_value: 123,
                model_config: 'UserConfiguration',
                marker_id: 'marker_1',
                filter_conditions: { status: 'active' }
              },
              {
                marker_type: 0,
                skip_dependency: false,
                workspace_id: 'workspace_2',
                model_namespace: 'Department',
                source_value: 456,
                model_config: 'DepartmentConfiguration',
                marker_id: 'marker_2'
              }
            ]
          }
        }

        result = test_instance.build_dependencies_list(record)

        expect(result.length).to eq(2)
        expect(result[0][:filter_conditions]).to eq({ status: 'active' })
        expect(result[1]).not_to have_key(:filter_conditions)
      end
    end
  end

  describe '#can_process_clone_data?' do
    let(:cloned_instance) { Account.current.current_instance || FactoryBot.create(:cloned_instance, { name: 'Test Instance', status: 'completed' }) }
    let(:config_set) { FactoryBot.create(:config_set, { workspace_id: Faker::Number.number(digits: 2), target_instance_id: cloned_instance.id }) }

    before do
      test_instance.flow_type = InstanceManagement::Helper::StoreDependenciesUtil::CLONE_TYPE
      test_instance.config_set_id = config_set.id
    end

    after do
      config_set.destroy
    end

    context 'when service_module_mapping has copy_only_referred flag' do
      it 'returns false and logs info message (lines 118-120)' do
        parent_inst_config = FactoryBot.create(:instance_configuration,
          entity_type: 'ServiceAsset',
          module_type: 'ServiceAssetConfiguration',
          entity_api_name: 'test_service_asset',
          workspace_api_name: 'global'
        )
        test_instance.parent_inst_config = parent_inst_config

        service_module_mapping = InstanceServiceModuleMapping.new(
          module_name: 'ServiceAsset',
          module_config_name: 'ServiceAssetConfiguration',
          instance_service: @service_rec,
          module_config_data: { 'copy_only_referred' => true }
        )

        allow(InstanceServiceModuleMapping).to receive(:remote_modules).and_return(InstanceServiceModuleMapping)
        allow(InstanceServiceModuleMapping).to receive(:find_by)
          .with(module_name: 'ServiceAsset', module_config_name: 'ServiceAssetConfiguration')
          .and_return(service_module_mapping)

        result = test_instance.can_process_clone_data?

        expect(result).to be false
        parent_inst_config.destroy
      end

      it 'returns false when copy_only_referred is a non-nil value (lines 118-120)' do
        parent_inst_config = FactoryBot.create(:instance_configuration,
          entity_type: 'D42Asset',
          module_type: 'D42AssetConfiguration',
          entity_api_name: 'test_d42_asset',
          workspace_api_name: 'global'
        )
        test_instance.parent_inst_config = parent_inst_config

        service_module_mapping = InstanceServiceModuleMapping.new(
          module_name: 'D42Asset',
          module_config_name: 'D42AssetConfiguration',
          instance_service: @service_rec,
          module_config_data: { 'copy_only_referred' => 'some_value' }
        )

        allow(InstanceServiceModuleMapping).to receive(:remote_modules).and_return(InstanceServiceModuleMapping)
        allow(InstanceServiceModuleMapping).to receive(:find_by)
          .with(module_name: 'D42Asset', module_config_name: 'D42AssetConfiguration')
          .and_return(service_module_mapping)

        result = test_instance.can_process_clone_data?

        expect(result).to be false
        parent_inst_config.destroy
      end
    end

    context 'when service_module_mapping does not have copy_only_referred flag' do
      it 'continues with normal processing' do
        parent_inst_config = FactoryBot.create(:instance_configuration,
          entity_type: 'User',
          module_type: 'UserConfiguration',
          entity_api_name: 'test_user_config',
          workspace_api_name: 'global'
        )
        test_instance.parent_inst_config = parent_inst_config

        service_module_mapping = InstanceServiceModuleMapping.new(
          module_name: 'User',
          module_config_name: 'UserConfiguration',
          instance_service: @service_rec,
          module_config_data: {}
        )

        allow(InstanceServiceModuleMapping).to receive(:remote_modules).and_return(InstanceServiceModuleMapping)
        allow(InstanceServiceModuleMapping).to receive(:find_by)
          .with(module_name: 'User', module_config_name: 'UserConfiguration')
          .and_return(service_module_mapping)

        result = test_instance.can_process_clone_data?

        expect(result).to be true
        parent_inst_config.destroy
      end
    end

    context 'when service_module_mapping is nil' do
      it 'continues with normal processing' do
        parent_inst_config = FactoryBot.create(:instance_configuration,
          entity_type: 'Ticket',
          module_type: 'TicketConfiguration',
          entity_api_name: 'test_ticket_config',
          workspace_api_name: 'global'
        )
        test_instance.parent_inst_config = parent_inst_config

        allow(InstanceServiceModuleMapping).to receive(:remote_modules).and_return(InstanceServiceModuleMapping)
        allow(InstanceServiceModuleMapping).to receive(:find_by)
          .with(module_name: 'Ticket', module_config_name: 'TicketConfiguration')
          .and_return(nil)

        result = test_instance.can_process_clone_data?

        expect(result).to be true
        parent_inst_config.destroy
      end
    end

    context 'when service_module_mapping has module_config_data as nil' do
      it 'continues with normal processing' do
        parent_inst_config = FactoryBot.create(:instance_configuration,
          entity_type: 'Agent',
          module_type: 'AgentConfiguration',
          entity_api_name: 'test_agent_config',
          workspace_api_name: 'global'
        )
        test_instance.parent_inst_config = parent_inst_config

        service_module_mapping = InstanceServiceModuleMapping.new(
          module_name: 'Agent',
          module_config_name: 'AgentConfiguration',
          instance_service: @service_rec,
          module_config_data: {}
        )

        allow(InstanceServiceModuleMapping).to receive(:remote_modules).and_return(InstanceServiceModuleMapping)
        allow(InstanceServiceModuleMapping).to receive(:find_by)
          .with(module_name: 'Agent', module_config_name: 'AgentConfiguration')
          .and_return(service_module_mapping)

        result = test_instance.can_process_clone_data?

        expect(result).to be true
        parent_inst_config.destroy
      end
    end

    context 'when flow_type is not CLONE_TYPE' do
      it 'returns false' do
        parent_inst_config = FactoryBot.create(:instance_configuration,
          entity_type: 'User',
          module_type: 'UserConfiguration',
          entity_api_name: 'test_user_flow',
          workspace_api_name: 'global'
        )
        test_instance.parent_inst_config = parent_inst_config
        test_instance.flow_type = 'live'

        result = test_instance.can_process_clone_data?

        expect(result).to be false
        parent_inst_config.destroy
      end
    end

    context 'when config_set_id is blank' do
      it 'returns false' do
        parent_inst_config = FactoryBot.create(:instance_configuration,
          entity_type: 'User',
          module_type: 'UserConfiguration',
          entity_api_name: 'test_user_blank',
          workspace_api_name: 'global'
        )
        test_instance.parent_inst_config = parent_inst_config
        test_instance.config_set_id = nil

        result = test_instance.can_process_clone_data?

        expect(result).to be false
        parent_inst_config.destroy
      end
    end
  end

  describe '#clone?' do
    it 'returns true when flow_type is CLONE_TYPE' do
      test_instance.flow_type = InstanceManagement::Helper::StoreDependenciesUtil::CLONE_TYPE
      expect(test_instance.clone?).to be true
    end

    it 'returns false when flow_type is not CLONE_TYPE' do
      test_instance.flow_type = 'live'
      expect(test_instance.clone?).to be false
    end
  end
end
