# frozen_string_literal: true

class AddSkipWsMigrationToD42Modules < ActiveRecord::Migration[6.1]
  shard :none

  D42_MODULES = %w[
    D42AssetCustomKeyConfiguration
    D42BuildingCustomKeyConfiguration
    D42CustomerCustomKeyConfiguration
    D42DeviceCustomKeyConfiguration
    D42HardwareCustomKeyConfiguration
    D42OrganisationCustomKeyConfiguration
    D42RackCustomKeyConfiguration
    D42ResourceCustomKeyConfiguration
    D42RoomCustomKeyConfiguration
    D42CloudInfrastructureCustomKeyConfiguration
    D42AssetNumberProfileConfiguration
    D42AssetTypeConfiguration
    D42AssetServiceLevelConfiguration
    D42BuildingConfiguration
    D42CustomerTypeConfiguration
    D42CustomerConfiguration
    D42OrganisationConfiguration
    D42CloudInfrastructureConfiguration
    D42PatchPanelPortTypeConfiguration
    D42PatchPanelModelConfiguration
    D42PatchPanelPortConfiguration
    D42PatchPanelModuleModelConfiguration
    D42TapModuleModelConfiguration
    D42PortsInTapModuleModelConfiguration
    D42RoomConfiguration
    D42RackConfiguration
    D42HardwareConfiguration
    D42ConnIdConfiguration
    D42DeviceCategoryConfiguration
    D42ChassisSlotConfiguration
    D42PhysicalSubtypeConfiguration
    D42ServiceLevelConfiguration
    D42SwitchConfiguration
    D42DeviceConfiguration
    D42AssetConfiguration
    D42ResourceConfiguration
    D42DeviceAliasConfiguration
    D42BusinessAppCustomKeyConfiguration
    D42BusinessAppMigrationGroupConfiguration
    D42BusinessAppCriticalityConfiguration
    D42BusinessAppConfiguration
    D42BusinessServiceTypeConfiguration
  ].freeze

  def self.up
    ActiveRecord::Base.transaction do
      InstanceServiceModuleMapping.where(module_config_name: D42_MODULES).find_each do |configuration|
        module_config_data = configuration.module_config_data || {}
        module_config_data['skip_ws_migration'] = true
        configuration.module_config_data = module_config_data
        configuration.save!
      end
    end
  end

  def self.down
    ActiveRecord::Base.transaction do
      InstanceServiceModuleMapping.where(module_config_name: D42_MODULES).find_each do |configuration|
        module_config_data = configuration.module_config_data || {}
        module_config_data.delete('skip_ws_migration')
        configuration.module_config_data = module_config_data
        configuration.save!
      end
    end
  end
end

