class AddD42ModulesSandbox < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    add_d42_module
  end

  def self.down
    remove_d42_associations(%w(D42AssetConfiguration D42AssetCustomKeyConfiguration D42AssetNumberProfileConfiguration D42AssetServiceLevelConfiguration D42AssetTypeConfiguration D42BuildingConfiguration D42BuildingCustomKeyConfiguration D42ChassisSlotConfiguration D42CloudInfrastructureConfiguration D42ConnIdConfiguration D42CustomerConfiguration D42CustomerCustomKeyConfiguration D42CustomerTypeConfiguration D42DeviceCategoryConfiguration D42DeviceConfiguration D42DeviceCustomKeyConfiguration D42HardwareConfiguration D42HardwareCustomKeyConfiguration D42OrganisationConfiguration D42OrganisationCustomKeyConfiguration D42PatchPanelModelConfiguration D42PatchPanelModuleModelConfiguration D42PatchPanelPortTypeConfiguration D42PhysicalSubtypeConfiguration D42RackConfiguration D42RackCustomKeyConfiguration D42ResourceConfiguration D42ResourceCustomKeyConfiguration D42RoomConfiguration D42RoomCustomKeyConfiguration D42ServiceLevelConfiguration D42SwitchConfiguration D42TapModuleModelConfiguration D42PortsInTapModuleModelConfiguration D42PatchPanelPortConfiguration D42CloudInfrastructureCustomKeyConfiguration D42DeviceAliasConfiguration D42BusinessAppCustomKeyConfiguration D42BusinessAppMigrationGroupConfiguration D42BusinessAppCriticalityConfiguration D42BusinessServiceTypeConfiguration D42BusinessAppConfiguration))
    InstanceServiceModuleMapping.where(module_config_name: %w(D42AssetConfiguration D42AssetCustomKeyConfiguration D42AssetNumberProfileConfiguration D42AssetServiceLevelConfiguration D42AssetTypeConfiguration D42BuildingConfiguration D42BuildingCustomKeyConfiguration D42ChassisSlotConfiguration D42CloudInfrastructureConfiguration D42ConnIdConfiguration D42CustomerConfiguration D42CustomerCustomKeyConfiguration D42CustomerTypeConfiguration D42DeviceCategoryConfiguration D42DeviceConfiguration D42DeviceCustomKeyConfiguration D42HardwareConfiguration D42HardwareCustomKeyConfiguration D42OrganisationConfiguration D42OrganisationCustomKeyConfiguration D42PatchPanelModelConfiguration D42PatchPanelModuleModelConfiguration D42PatchPanelPortTypeConfiguration D42PhysicalSubtypeConfiguration D42RackConfiguration D42RackCustomKeyConfiguration D42ResourceConfiguration D42ResourceCustomKeyConfiguration D42RoomConfiguration D42RoomCustomKeyConfiguration D42ServiceLevelConfiguration D42SwitchConfiguration D42TapModuleModelConfiguration D42PortsInTapModuleModelConfiguration D42PatchPanelPortConfiguration D42CloudInfrastructureCustomKeyConfiguration D42DeviceAliasConfiguration D42BusinessAppCustomKeyConfiguration D42BusinessAppMigrationGroupConfiguration D42BusinessAppCriticalityConfiguration D42BusinessServiceTypeConfiguration D42BusinessAppConfiguration))&.destroy_all
  end

  def self.remove_d42_associations(modules_to_rem)
    ActiveRecord::Base.transaction do
      modules_to_rem.each do |mod|
        cur_mod = InstanceServiceModuleMapping.find_by(module_config_name: mod)
        next unless cur_mod.present?
        old_configuration = InstanceServiceModuleMapping.find_by(prev_module_config: mod)
        if old_configuration.present?
          old_configuration.prev_module_config = cur_mod.prev_module_config
          old_configuration.save!
        end

        old_ui_configuration = InstanceServiceModuleMapping.find_by(prev_ui_module_config: mod)
        if old_ui_configuration.present?
          old_ui_configuration.prev_ui_module_config = cur_mod.prev_ui_module_config
          old_ui_configuration.save!
        end
      end
    end

  end

  def self.add_d42_module
    service_name = 'Device42'
    instance_service = InstanceService.find_by(name: service_name)

    modules = [
      {
        module_name: 'asset_custom_key',
        module_config_name: 'D42AssetCustomKeyConfiguration',
        prev_module_config: 'AssetTypeFieldConfiguration',
        prev_ui_module_config: 'D42DeviceCustomKeyConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42AssetCustomKeyConfiguration']
      },
      {
        module_name: 'building_custom_key',
        module_config_name: 'D42BuildingCustomKeyConfiguration',
        prev_module_config: 'D42AssetCustomKeyConfiguration',
        prev_ui_module_config: 'D42OrganisationCustomKeyConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42BuildingCustomKeyConfiguration']
      },
      {
        module_name: 'customer_custom_key',
        module_config_name: 'D42CustomerCustomKeyConfiguration',
        prev_module_config: 'D42BuildingCustomKeyConfiguration',
        prev_ui_module_config: 'D42ResourceCustomKeyConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42CustomerCustomKeyConfiguration']
      },
      {
        module_name: 'device_custom_key',
        module_config_name: 'D42DeviceCustomKeyConfiguration',
        prev_module_config: 'D42CustomerCustomKeyConfiguration',
        prev_ui_module_config: 'AssetTypeFieldConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42DeviceCustomKeyConfiguration']
      },
      {
        module_name: 'hardware_custom_key',
        module_config_name: 'D42HardwareCustomKeyConfiguration',
        prev_module_config: 'D42DeviceCustomKeyConfiguration',
        prev_ui_module_config: 'D42CloudInfrastructureCustomKeyConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42HardwareCustomKeyConfiguration']
      },
      {
        module_name: 'organisation_custom_key',
        module_config_name: 'D42OrganisationCustomKeyConfiguration',
        prev_module_config: 'D42HardwareCustomKeyConfiguration',
        prev_ui_module_config: 'D42CustomerCustomKeyConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42OrganisationCustomKeyConfiguration']
      },
      {
        module_name: 'rack_custom_key',
        module_config_name: 'D42RackCustomKeyConfiguration',
        prev_module_config: 'D42OrganisationCustomKeyConfiguration',
        prev_ui_module_config: 'D42RoomCustomKeyConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42RackCustomKeyConfiguration']
      },
      {
        module_name: 'resource_custom_key',
        module_config_name: 'D42ResourceCustomKeyConfiguration',
        prev_module_config: 'D42RackCustomKeyConfiguration',
        prev_ui_module_config: 'D42AssetCustomKeyConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42ResourceCustomKeyConfiguration']
      },
      {
        module_name: 'room_custom_key',
        module_config_name: 'D42RoomCustomKeyConfiguration',
        prev_module_config: 'D42ResourceCustomKeyConfiguration',
        prev_ui_module_config: 'D42BuildingCustomKeyConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42RoomCustomKeyConfiguration']
      },
      {
        module_name: 'cloudinfrastructure_custom_key',
        module_config_name: 'D42CloudInfrastructureCustomKeyConfiguration',
        prev_module_config: 'D42RoomCustomKeyConfiguration',
        prev_ui_module_config: 'D42RackCustomKeyConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42CloudInfrastructureCustomKeyConfiguration']
      },
      {
        module_name: 'asset_number_profile',
        module_config_name: 'D42AssetNumberProfileConfiguration',
        prev_module_config: 'D42BusinessServiceTypeConfiguration',
        prev_ui_module_config: 'D42ResourceConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42AssetNumberProfileConfiguration']
      },
      {
        module_name: 'AssetType',
        module_config_name: 'D42AssetTypeConfiguration',
        prev_module_config: 'D42AssetNumberProfileConfiguration',
        prev_ui_module_config: 'D42BusinessAppCustomKeyConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42AssetTypeConfiguration']
      },
      {
        module_name: 'asset_service_level',
        module_config_name: 'D42AssetServiceLevelConfiguration',
        prev_module_config: 'D42AssetTypeConfiguration',
        prev_ui_module_config: 'D42BusinessServiceTypeConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42AssetServiceLevelConfiguration']
      },
      {
        module_name: 'Building',
        module_config_name: 'D42BuildingConfiguration',
        prev_module_config: 'D42AssetServiceLevelConfiguration',
        prev_ui_module_config: 'D42PhysicalSubtypeConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42BuildingConfiguration']
      },
      {
        module_name: 'CustomerType',
        module_config_name: 'D42CustomerTypeConfiguration',
        prev_module_config: 'D42BuildingConfiguration',
        prev_ui_module_config: 'D42BuildingConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42CustomerTypeConfiguration']
      },
      {
        module_name: 'Customer',
        module_config_name: 'D42CustomerConfiguration',
        prev_module_config: 'D42CustomerTypeConfiguration',
        prev_ui_module_config: 'D42AssetNumberProfileConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42CustomerConfiguration']
      },
      {
        module_name: 'organisation',
        module_config_name: 'D42OrganisationConfiguration',
        prev_module_config: 'D42CustomerConfiguration',
        prev_ui_module_config: 'D42RackConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42OrganisationConfiguration']
      },
      {
        module_name: 'CloudInfrastructure',
        module_config_name: 'D42CloudInfrastructureConfiguration',
        prev_module_config: 'D42OrganisationConfiguration',
        prev_ui_module_config: 'D42CustomerConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42CloudInfrastructureConfiguration']
      },
      {
        module_name: 'PatchPanelPortType',
        module_config_name: 'D42PatchPanelPortTypeConfiguration',
        prev_module_config: 'D42CloudInfrastructureConfiguration',
        prev_ui_module_config: 'D42CloudInfrastructureConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42PatchPanelPortTypeConfiguration']
      },
      {
        module_name: 'patch_panel_model',
        module_config_name: 'D42PatchPanelModelConfiguration',
        prev_module_config: 'D42PatchPanelPortTypeConfiguration',
        prev_ui_module_config: 'D42PatchPanelPortTypeConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42PatchPanelModelConfiguration']
      },
      {
        module_name: 'patch_panel_module_model',
        module_config_name: 'D42PatchPanelModuleModelConfiguration',
        prev_module_config: 'D42PatchPanelModelConfiguration',
        prev_ui_module_config: 'D42PatchPanelModelConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42PatchPanelModuleModelConfiguration']
      },
      {
        module_name: 'patch_panel_port',
        module_config_name: 'D42PatchPanelPortConfiguration',
        prev_module_config: 'D42PatchPanelModuleModelConfiguration',
        prev_ui_module_config: 'D42PatchPanelModuleModelConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42PatchPanelPortConfiguration']
      },
      {
        module_name: 'tap_module_model',
        module_config_name: 'D42TapModuleModelConfiguration',
        prev_module_config: 'D42PatchPanelPortConfiguration',
        prev_ui_module_config: 'D42PatchPanelPortConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42TapModuleModelConfiguration']
      },
      {
        module_name: 'ports_in_tap_module_model',
        module_config_name: 'D42PortsInTapModuleModelConfiguration',
        prev_module_config: 'D42TapModuleModelConfiguration',
        prev_ui_module_config: 'D42TapModuleModelConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42PortsInTapModuleModelConfiguration']
      },
      {
        module_name: 'Room',
        module_config_name: 'D42RoomConfiguration',
        prev_module_config: 'D42PortsInTapModuleModelConfiguration',
        prev_ui_module_config: 'D42BuildingConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42RoomConfiguration']
      },
      {
        module_name: 'Rack',
        module_config_name: 'D42RackConfiguration',
        prev_module_config: 'D42RoomConfiguration',
        prev_ui_module_config: 'D42RoomConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42RackConfiguration']
      },
      {
        module_name: 'physicalsubtype',
        module_config_name: 'D42PhysicalSubtypeConfiguration',
        prev_module_config: 'D42RackConfiguration',
        prev_ui_module_config: 'D42BusinessAppMigrationGroupConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42PhysicalSubtypeConfiguration']
      },
      {
        module_name: 'Hardware',
        module_config_name: 'D42HardwareConfiguration',
        prev_module_config: 'D42PhysicalSubtypeConfiguration',
        prev_ui_module_config: 'D42RackConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42HardwareConfiguration']
      },
      {
        module_name: 'ConnID',
        module_config_name: 'D42ConnIdConfiguration',
        prev_module_config: 'D42HardwareConfiguration',
        prev_ui_module_config: 'D42PortsInTapModuleModelConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42ConnIdConfiguration']
      },
      {
        module_name: 'DeviceCategory',
        module_config_name: 'D42DeviceCategoryConfiguration',
        prev_module_config: 'D42ConnIdConfiguration',
        prev_ui_module_config: 'D42ConnIdConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42DeviceCategoryConfiguration']
      },
      {
        module_name: 'chassis_slot',
        module_config_name: 'D42ChassisSlotConfiguration',
        prev_module_config: 'D42DeviceCategoryConfiguration',
        prev_ui_module_config: 'D42DeviceCategoryConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42ChassisSlotConfiguration']
      },
      {
        module_name: 'service_level',
        module_config_name: 'D42ServiceLevelConfiguration',
        prev_module_config: 'D42ChassisSlotConfiguration',
        prev_ui_module_config: 'D42AssetServiceLevelConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42ServiceLevelConfiguration']
      },
      {
        module_name: 'switch',
        module_config_name: 'D42SwitchConfiguration',
        prev_module_config: 'D42ServiceLevelConfiguration',
        prev_ui_module_config: 'D42ChassisSlotConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42SwitchConfiguration']
      },
      {
        module_name: 'Device',
        module_config_name: 'D42DeviceConfiguration',
        prev_module_config: 'D42SwitchConfiguration',
        prev_ui_module_config: 'D42OrganisationConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42DeviceConfiguration']
      },
      {
        module_name: 'Asset',
        module_config_name: 'D42AssetConfiguration',
        prev_module_config: 'D42BusinessAppConfiguration',
        prev_ui_module_config: 'D42DeviceAliasConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42AssetConfiguration']
      },
      {
        module_name: 'Resource',
        module_config_name: 'D42ResourceConfiguration',
        prev_module_config: 'D42AssetConfiguration',
        prev_ui_module_config: 'D42AssetConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42ResourceConfiguration']
      },
      {
        module_name: 'device_alias',
        module_config_name: 'D42DeviceAliasConfiguration',
        prev_module_config: 'D42DeviceConfiguration',
        prev_ui_module_config: 'D42DeviceConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42DeviceAliasConfiguration']
      },
      {
        module_name: 'businessapp_custom_key',
        module_config_name: 'D42BusinessAppCustomKeyConfiguration',
        prev_module_config: 'D42CloudInfrastructureCustomKeyConfiguration',
        prev_ui_module_config: 'D42HardwareCustomKeyConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42BusinessAppCustomKeyConfiguration']
      },
      {
        module_name: 'BusinessAppMigrationGroup',
        module_config_name: 'D42BusinessAppMigrationGroupConfiguration',
        prev_module_config: 'D42BusinessAppCustomKeyConfiguration',
        prev_ui_module_config: 'D42BusinessAppCriticalityConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42BusinessAppMigrationGroupConfiguration']
      },
      {
        module_name: 'BusinessAppCriticality',
        module_config_name: 'D42BusinessAppCriticalityConfiguration',
        prev_module_config: 'D42BusinessAppMigrationGroupConfiguration',
        prev_ui_module_config: 'D42ServiceLevelConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42BusinessAppCriticalityConfiguration']
      },
      {
        module_name: 'BusinessServiceType',
        module_config_name: 'D42BusinessServiceTypeConfiguration',
        prev_module_config: 'D42BusinessAppCriticalityConfiguration',
        prev_ui_module_config: 'D42AssetTypeConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42BusinessServiceTypeConfiguration']
      },
      {
        module_name: 'BusinessApp',
        module_config_name: 'D42BusinessAppConfiguration',
        prev_module_config: 'D42DeviceAliasConfiguration',
        prev_ui_module_config: 'D42SwitchConfiguration',
        instance_service_id: instance_service.id,
        module_config_data: InstanceManagement::Constants::CONFIGURATIONS['D42BusinessAppConfiguration']
      }
    ]
    ActiveRecord::Base.transaction do
      modules.each do |service_module_hash|
        add_micro_service_module(service_module_hash)
      end
    end
  end

  def self.add_micro_service_module(service_module_hash)
    old_configuration = InstanceServiceModuleMapping.find_by(prev_module_config: service_module_hash[:prev_module_config])
    if old_configuration.present?
      old_configuration.prev_module_config = service_module_hash[:module_config_name]
      old_configuration.save!
    end

    old_ui_configuration = InstanceServiceModuleMapping.find_by(prev_ui_module_config: service_module_hash[:prev_ui_module_config])
    if old_ui_configuration.present?
      old_ui_configuration.prev_ui_module_config = service_module_hash[:module_config_name]
      old_ui_configuration.save!
    end

    instance_service_module_mapping = InstanceServiceModuleMapping.find_or_create_by(service_module_hash)
    instance_service_module_mapping.status = InstanceServiceModuleMapping.statuses[:active]
    instance_service_module_mapping.save!
    Rails.logger.debug "Instance service module mapping  requested condition-> #{instance_service_module_mapping.inspect} \n"
  end
end