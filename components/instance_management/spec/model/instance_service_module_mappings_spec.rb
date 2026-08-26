# frozen_string_literal: true
require_relative '../spec_helper'

RSpec.describe InstanceServiceModuleMapping, type: :model do

  after(:all) do
    InstanceServiceModuleMapping.destroy_all
    InstanceService.destroy_all
  end

  describe 'validations' do
    it 'validates presence of instance_service_id' do
      instance_service_module_mapping = FactoryBot.build(:instance_service_module_mapping, instance_service_id: FactoryBot.create(:instance_service).id)
      expect { instance_service_module_mapping.validate_service_id }.not_to raise_error
      instance_service_module_mapping.save!
    end

    it 'raises an error if instance_service_id is invalid' do
      instance_service_module_mapping = FactoryBot.build(:instance_service_module_mapping)
      instance_service_module_mapping.instance_service_id = nil
      expect { instance_service_module_mapping.validate_service_id }.to raise_error(ActiveRecord::Rollback, 'Invalid instance_service_id value')
      instance_service_module_mapping.save!
    end
  end

  describe 'callbacks' do
    it 'clears caches after commit' do
      instance_service_module_mapping = FactoryBot.build(:instance_service_module_mapping)
      expect(Cache::Memcache::InstanceModulesConfiguration).to receive(:clear_all_caches)
      instance_service_module_mapping.run_callbacks(:commit)
    end
  end

  describe 'scopes and methods' do
    # before(:each), not before(:all): examples mutate shared rows (e.g. #set_active_status
    # activates @inactive_mapping); random order would leave stale state for other examples.
    before do
      @instance_service = FactoryBot.create(:instance_service, is_remote: false)
      @remote_instance_service = FactoryBot.create(:instance_service, is_remote: true)
      @instance_service.update!(verified: true)
      @active_mapping = FactoryBot.create(:instance_service_module_mapping, instance_service_id: @instance_service.id, status: :active)
      @inactive_mapping = FactoryBot.create(:instance_service_module_mapping, instance_service_id: @instance_service.id, status: :inactive)
      @remote_mapping = FactoryBot.create(:instance_service_module_mapping, instance_service_id: @remote_instance_service.id, status: :active)
      @local_mapping = FactoryBot.create(:instance_service_module_mapping, instance_service_id: @instance_service.id, status: :active)
    end

    it 'returns active records' do
      active_mappings = InstanceServiceModuleMapping.active_modules
      expect(active_mappings).to include(@active_mapping)
      expect(active_mappings).not_to include(@inactive_mapping)
    end

    it 'returns remote records' do
      remote_mappings = InstanceServiceModuleMapping.remote_modules
      expect(remote_mappings).to include(@remote_mapping)
      expect(remote_mappings).not_to include(@local_mapping)
    end

    it 'returns active remote modules' do
      active_remote_mappings = InstanceServiceModuleMapping.active_remote_modules
      expect(active_remote_mappings).to include(@remote_mapping)
      expect(active_remote_mappings).not_to include(@active_mapping)
      expect(active_remote_mappings).not_to include(@local_mapping)
      expect(active_remote_mappings).not_to include(@inactive_mapping)
    end

    describe '#active?' do
      it 'returns true if status is active' do
        expect(@active_mapping.active?).to be true
      end

      it 'returns false if status is not active' do
        expect(@inactive_mapping.active?).to be false
      end
    end

    describe '#set_active_status' do
      it 'sets the status to active' do
        @inactive_mapping.set_active_status
        expect(@inactive_mapping.status).to eq('active')
      end
    end

    describe '#global_module' do
      it 'returns global module configuration data' do
        @active_mapping.module_config_data = { local: 'false', global: 'true', visible: 'true' }
        expect(@active_mapping.global_module).to eq('true')
        expect(@active_mapping.local_module).to eq('false')
      end
    end

    describe '#local_module' do
      it 'returns local module configuration data' do
        @active_mapping.module_config_data = { local: 'true', global: 'false', visible: 'true' }
        expect(@active_mapping.global_module).to eq('false')
        expect(@active_mapping.local_module).to eq('true')
      end
    end
  end
end
