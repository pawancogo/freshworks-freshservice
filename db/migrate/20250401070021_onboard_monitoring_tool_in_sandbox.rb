class OnboardMonitoringToolInSandbox < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    onboard_service_asset_module
    onboard_monitoring_tool_module
  end

  def self.down
    InstanceService.where(name: %w(Freshservice ams))&.destroy_all
    InstanceServiceModuleMapping.where(module_config_name: %w(ServiceAssetConfiguration IntegrationConfiguration))&.destroy_all
  end

  def self.onboard_service_asset_module
    # To onboard a microservice to sandbox
    service_name = 'Freshservice'
    service_url = "prakash.freshtitans.com/api/_/sandbox-management/sdk"
    instance_service = add_instance_service(service_name, service_url, false)

    # To onboard a module to sandbox
    service_module_hash = {
      module_name: 'Cmdb::ConfigItem',
      module_config_name: 'ServiceAssetConfiguration',
      instance_service_id: instance_service.id,
    }
    previous_module_configuration = 'AssetConfiguration'
    module_configuration_data = {
      global: false,
      visible: false,
      has_dependency: false,
      local: true,
      flags_required: [:er_monitor_tool_sandbox]
    }
    add_micro_service_module(service_module_hash, module_configuration_data, previous_module_configuration)
  end

  def self.onboard_monitoring_tool_module
    # To onboard a microservice to sandbox
    service_name = 'ams'
    service_url = "prakash.alerts.freshtitans.com/api/_/ams/sandbox-management/sdk"
    instance_service = add_instance_service(service_name, service_url, true)

    # To onboard a module to sandbox
    service_module_hash = {
      module_name: 'Integration',
      module_config_name: 'IntegrationConfiguration',
      instance_service_id: instance_service.id,
    }
    previous_module_configuration = 'BusinessObjectConfiguration'
    module_configuration_data = {
      global: false,
      visible: true,
      has_dependency: false,
      local: true,
      non_bs_template: true,
      flags_required: [:er_monitor_tool_sandbox],
      url: '/ws/%{workspace_id}/a/admin/itom/alert-integrations/%{entity_id}'
    }
    add_micro_service_module(service_module_hash, module_configuration_data, previous_module_configuration)
  end

  def self.add_instance_service(service_name, service_url, is_remote)
    instance_service = InstanceService.find_or_initialize_by(name: service_name)
    instance_service.host_url = service_url
    instance_service.is_remote = is_remote
    instance_service.save!
    Rails.logger.info "Primary token => #{instance_service.decrypted_primary_token}"
    puts "Primary token => #{instance_service.decrypted_primary_token}"
    instance_service
  end

  def self.add_micro_service_module(service_module_hash, module_configuration_data, previous_module_configuration)
    ActiveRecord::Base.transaction do
      old_configuration = InstanceServiceModuleMapping.find_by(prev_module_config: previous_module_configuration)
      if old_configuration.present?
        old_configuration.prev_module_config = service_module_hash[:module_config_name]
        old_configuration.save!
      end

      instance_service_module_mapping = InstanceServiceModuleMapping.find_or_create_by(service_module_hash)
      instance_service_module_mapping.prev_module_config = previous_module_configuration
      instance_service_module_mapping.module_config_data = module_configuration_data
      instance_service_module_mapping.save!
      Rails.logger.info "Instance service module mapping -> #{instance_service_module_mapping.inspect}"
      puts "Instance service module mapping -> #{instance_service_module_mapping.inspect}"
    end
  end
end
