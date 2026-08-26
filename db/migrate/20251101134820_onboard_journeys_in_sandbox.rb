# frozen_string_literal: true
class OnboardJourneysInSandbox < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    journeys_configs = YAML.load_file(Rails.root.join('config/journeys.yml'))&.deep_symbolize_keys
    add_journey_module("http://#{journeys_configs[:domain]}/api/channel/journeys/sandbox-management/sdk")
  end

  def self.down
    remove_journey_associations
    InstanceServiceModuleMapping.where(module_config_name: %w(JourneyConfiguration))&.destroy_all
    InstanceService.find_by(name: 'Journey').destroy!
  end

  def self.remove_journey_associations
    ActiveRecord::Base.transaction do
      journey_configuration = InstanceServiceModuleMapping.find_by(module_config_name: 'JourneyConfiguration')
      old_configuration = InstanceServiceModuleMapping.find_by(prev_module_config: 'JourneyConfiguration')
      if old_configuration.present?
        old_configuration.prev_module_config =  journey_configuration.prev_module_config
        old_configuration.save!
      end

      old_ui_configuration = InstanceServiceModuleMapping.find_by(prev_ui_module_config: 'JourneyConfiguration')
      if old_ui_configuration.present?
        old_ui_configuration.prev_ui_module_config = journey_configuration.prev_module_config
        old_ui_configuration.save!
      end
    end
  end

  def self.add_journey_module(service_url)
    service_name = 'Journey'
    instance_service = add_instance_service(service_name, service_url, true)

    service_module_hash = {
      module_name: 'Journey',
      module_config_name: 'JourneyConfiguration',
      instance_service_id: instance_service.id,
    }
    module_configuration_data = InstanceManagement::Constants::CONFIGURATIONS['JourneyConfiguration']
    previous_module_configuration = 'StateFlowConfiguration'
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
      instance_service_module_mapping.status = InstanceServiceModuleMapping.statuses[:in_progress]
      instance_service_module_mapping.save!
      Rails.logger.debug "Instance service module mapping  requested condition-> #{instance_service_module_mapping.inspect} \n"
    end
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
end
