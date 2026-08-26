# frozen_string_literal: true
class OnboardAssignmentPolicyInSandbox < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    add_assignment_policy_module
  end

  def self.down
    remove_assignment_policy_module
    InstanceServiceModuleMapping.where(module_config_name: %w(TicketAssignmentPolicyConfiguration))&.destroy_all
  end

  def self.remove_assignment_policy_module
    InstanceService.where(name: %w(FreshserviceRemote))&.destroy_all
    ActiveRecord::Base.transaction do
      ticketAssignmentPolicyConfiguration = InstanceServiceModuleMapping.find_by(module_config_name: 'TicketAssignmentPolicyConfiguration')
      old_configuration = InstanceServiceModuleMapping.find_by(prev_module_config: 'TicketAssignmentPolicyConfiguration')
      if old_configuration.present?
        old_configuration.prev_module_config =  ticketAssignmentPolicyConfiguration.prev_module_config
        old_configuration.save!
      end

      old_ui_configuration = InstanceServiceModuleMapping.find_by(prev_ui_module_config: 'TicketAssignmentPolicyConfiguration')
      if old_ui_configuration.present?
        old_ui_configuration.prev_ui_module_config = ticketAssignmentPolicyConfiguration.prev_module_config
        old_ui_configuration.save!
      end
    end
  end

  def self.add_assignment_policy_module
    host_url = InstanceService.find_by(name: "Freshservice").host_url
    instance_service = add_instance_service('FreshserviceRemote', host_url, 1)

    service_module_hash = {
      module_name: 'IntelligentAssignment::Policy',
      module_config_name: 'TicketAssignmentPolicyConfiguration',
      instance_service_id: instance_service.id,
    }
    previous_module_configuration = 'RequestedForConditionsConfiguration'
    previous_ui_module_configuration = 'IntegrationConfiguration'
    module_configuration_data = InstanceManagement::Constants::CONFIGURATIONS['TicketAssignmentPolicyConfiguration']
    add_micro_service_module(service_module_hash, module_configuration_data, previous_module_configuration, previous_ui_module_configuration)
  end

  def self.add_instance_service(service_name, service_url, is_remote)
    instance_service = InstanceService.find_or_initialize_by(name: service_name)
    instance_service.host_url = service_url
    instance_service.is_remote = is_remote
    instance_service.verified = true
    instance_service.save!
    Rails.logger.info "Primary token => #{instance_service.decrypted_primary_token}"
    puts "Primary token => #{instance_service.decrypted_primary_token}"
    instance_service
  end

  def self.add_micro_service_module(service_module_hash, module_configuration_data, previous_module_configuration, prev_ui_module_config)
    ActiveRecord::Base.transaction do
      old_configuration = InstanceServiceModuleMapping.find_by(prev_module_config: previous_module_configuration)
      if old_configuration.present?
        old_configuration.prev_module_config = service_module_hash[:module_config_name]
        old_configuration.save!
      end

      old_ui_configuration = InstanceServiceModuleMapping.find_by(prev_ui_module_config: prev_ui_module_config)
      if old_ui_configuration.present?
        old_ui_configuration.prev_ui_module_config = service_module_hash[:module_config_name]
        old_ui_configuration.save!
      end

      instance_service_module_mapping = InstanceServiceModuleMapping.find_or_create_by(service_module_hash)
      instance_service_module_mapping.prev_module_config = previous_module_configuration
      instance_service_module_mapping.module_config_data = module_configuration_data
      instance_service_module_mapping.prev_ui_module_config = prev_ui_module_config
      instance_service_module_mapping.status = InstanceServiceModuleMapping.statuses[:active]
      instance_service_module_mapping.save!
      Rails.logger.debug "Instance service module mapping  requested condition-> #{instance_service_module_mapping.inspect} \n"
    end
  end
end