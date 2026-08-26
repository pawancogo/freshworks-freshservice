# frozen_string_literal: true
class OnboardWorkScheduleInSandbox < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    add_workschedule_module
  end

  def self.down
    remove_workschedule_associations
    InstanceServiceModuleMapping.where(module_config_name: %w(WorkScheduleConfiguration))&.destroy_all
  end

  def self.remove_workschedule_associations
    ActiveRecord::Base.transaction do
      workScheduleConfiguration = InstanceServiceModuleMapping.find_by(module_config_name: 'WorkScheduleConfiguration')
      old_configuration = InstanceServiceModuleMapping.find_by(prev_module_config: 'WorkScheduleConfiguration')
      if old_configuration.present?
        old_configuration.prev_module_config =  workScheduleConfiguration.prev_module_config
        old_configuration.save!
      end

      old_ui_configuration = InstanceServiceModuleMapping.find_by(prev_ui_module_config: 'WorkScheduleConfiguration')
      if old_ui_configuration.present?
        old_ui_configuration.prev_ui_module_config = workScheduleConfiguration.prev_module_config
        old_ui_configuration.save!
      end
    end
  end

  def self.add_workschedule_module
    service_name = 'Freshservice'
    instance_service = InstanceService.find_by(name: service_name)

    service_module_hash = {
      module_name: 'WorkSchedule',
      module_config_name: 'WorkScheduleConfiguration',
      instance_service_id: instance_service.id,
    }
    previous_module_configuration = 'BusinessCalendarConfiguration'
    module_configuration_data = InstanceManagement::Constants::CONFIGURATIONS['WorkScheduleConfiguration']
    add_micro_service_module(service_module_hash, module_configuration_data, previous_module_configuration)
  end

  def self.add_micro_service_module(service_module_hash, module_configuration_data, previous_module_configuration)
    ActiveRecord::Base.transaction do
      old_configuration = InstanceServiceModuleMapping.find_by(prev_module_config: previous_module_configuration)
      if old_configuration.present?
        old_configuration.prev_module_config = service_module_hash[:module_config_name]
        old_configuration.save!
      end

      old_ui_configuration = InstanceServiceModuleMapping.find_by(prev_ui_module_config: previous_module_configuration)
      if old_ui_configuration.present?
        old_ui_configuration.prev_ui_module_config = service_module_hash[:module_config_name]
        old_ui_configuration.save!
      end

      instance_service_module_mapping = InstanceServiceModuleMapping.find_or_create_by(service_module_hash)
      instance_service_module_mapping.prev_module_config = previous_module_configuration
      instance_service_module_mapping.module_config_data = module_configuration_data
      instance_service_module_mapping.prev_ui_module_config = previous_module_configuration
      instance_service_module_mapping.status = InstanceServiceModuleMapping.statuses[:active]
      instance_service_module_mapping.save!
      Rails.logger.debug "Instance service module mapping  requested condition-> #{instance_service_module_mapping.inspect} \n"
    end
  end
end
