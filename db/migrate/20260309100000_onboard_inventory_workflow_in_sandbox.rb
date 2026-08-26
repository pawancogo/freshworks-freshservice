# frozen_string_literal: true
class OnboardInventoryWorkflowInSandbox < ActiveRecord::Migration[6.1]
  shard :none

  INVENTORY_WORKFLOW_CONFIG = 'InventoryWorkflowServiceConfiguration'

  FLAG = 'itam_powered_from_device42'

  MODULE_CONFIG_NAMES = %w[
    PurchaseOrderFieldConfiguration
    VendorFieldConfiguration
    SoftwareFieldConfiguration
    RelationshipTypeConfiguration
    AssetTypeConfiguration
    AssetTypeFieldConfiguration
    ProductConfiguration
    VendorConfiguration
    AssetDepreciationConfiguration
    AssetEventWorkflowConfiguration
    AssetScheduleWorkflowConfiguration
  ].freeze

  def self.up
    add_inventory_workflow_modules
    connection = ActiveRecord::Base.connection
    connection.execute("INSERT INTO schema_migrations (version) VALUES (20260309100000)")
    puts "Inserted version 20260309100000 into schema_migrations."
    add_flag_ignorals
    puts "Added flag ignorals to legacy ITAM module mappings."
  end

  def self.down
    remove_inventory_workflow_associations
    InstanceServiceModuleMapping.where(
      module_config_name: INVENTORY_WORKFLOW_CONFIG
    ).destroy_all
  end

  def self.add_flag_ignorals
    InstanceServiceModuleMapping.where(module_config_name: MODULE_CONFIG_NAMES).find_each do |configuration|
      module_config_data = configuration.module_config_data || {}
      module_config_data['flags_ignored'] = [FLAG]
      configuration.module_config_data = module_config_data
      configuration.save!
    end
  end

  def self.add_inventory_workflow_modules
    service = InstanceService.find_by(name: 'workflow_service')
    unless service
      Rails.logger.info 'workflow_service InstanceService not found. Skipping inventory workflow onboarding.'
      return
    end

    config = {
      service_module_hash: {
        module_name: 'WorkflowService::InventoryWorkflow',
        module_config_name: INVENTORY_WORKFLOW_CONFIG,
        instance_service_id: service.id
      },
      module_configuration_data: InstanceManagement::Constants::CONFIGURATIONS[INVENTORY_WORKFLOW_CONFIG],
      previous_module_configuration: 'WorkflowServiceConfiguration',
      previous_ui_module_configuration: 'WorkflowServiceConfiguration'
    }

    add_micro_service_module(
      config[:service_module_hash],
      config[:module_configuration_data],
      config[:previous_module_configuration],
      config[:previous_ui_module_configuration]
    )
  end

  def self.remove_inventory_workflow_associations
    ActiveRecord::Base.transaction do
      service_configuration = InstanceServiceModuleMapping.find_by(
        module_config_name: INVENTORY_WORKFLOW_CONFIG
      )
      return unless service_configuration

      old_configuration = InstanceServiceModuleMapping.find_by(
        prev_module_config: INVENTORY_WORKFLOW_CONFIG
      )
      if old_configuration.present?
        old_configuration.update!(prev_module_config: service_configuration.prev_module_config)
      end

      old_ui_configuration = InstanceServiceModuleMapping.find_by(
        prev_ui_module_config: INVENTORY_WORKFLOW_CONFIG
      )
      if old_ui_configuration.present?
        old_ui_configuration.update!(
          prev_ui_module_config: service_configuration.prev_ui_module_config
        )
      end
    end
  end

  def self.add_micro_service_module(service_module_hash, module_configuration_data, previous_module_configuration, prev_ui_module_config)
    ActiveRecord::Base.transaction do
      old_configuration = InstanceServiceModuleMapping.find_by(
        prev_module_config: previous_module_configuration
      )
      if old_configuration.present?
        old_configuration.update!(prev_module_config: service_module_hash[:module_config_name])
      end

      old_ui_configuration = InstanceServiceModuleMapping.find_by(
        prev_ui_module_config: prev_ui_module_config
      )
      if old_ui_configuration.present?
        old_ui_configuration.update!(prev_ui_module_config: service_module_hash[:module_config_name])
      end

      instance_service_module_mapping = InstanceServiceModuleMapping.find_or_create_by(service_module_hash)

      instance_service_module_mapping.update!(
        prev_module_config: previous_module_configuration,
        module_config_data: module_configuration_data,
        prev_ui_module_config: prev_ui_module_config,
        status: InstanceServiceModuleMapping.statuses[:active]
      )

      Rails.logger.debug "Instance service module mapping -> #{instance_service_module_mapping.inspect}"
    end
  end
end
