# frozen_string_literal: true
class OnboardProblemBusinessRuleInSandbox < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    add_problem_business_rule_and_shared_picklists_value_module
  end

  def self.down
    service_module_arr = %w[ItilSharedPicklistConfiguration ProblemBusinessRuleConfiguration]
    remove_problem_business_rule_and_shared_picklists_value_module(service_module_arr)
    InstanceServiceModuleMapping.where(module_config_name: service_module_arr).destroy_all
  end

  def self.remove_problem_business_rule_and_shared_picklists_value_module(service_module_arr)    
    ActiveRecord::Base.transaction do
      service_module_arr.each do |service_module|
        service_configuration = InstanceServiceModuleMapping.find_by(module_config_name: service_module)
        old_configuration = InstanceServiceModuleMapping.find_by(prev_module_config: service_module)

        if old_configuration.present?
          old_configuration.prev_module_config =  service_configuration.prev_module_config
          old_configuration.save!
        end

        old_ui_configuration = InstanceServiceModuleMapping.find_by(prev_ui_module_config: service_module)
        if old_ui_configuration.present?
          old_ui_configuration.prev_ui_module_config = service_configuration.prev_module_config
          old_ui_configuration.save!
        end
      end
    end
  end

  def self.add_problem_business_rule_and_shared_picklists_value_module
    freshservice_instance = InstanceService.find_by(name: "Freshservice")
    freshservice_remote_instance = InstanceService.find_by(name: "FreshserviceRemote")

    service_module_arr = [
      {
        module_name: 'Itil::SharedPicklistValue',
        module_config_name: 'ItilSharedPicklistConfiguration',
        instance_service_id: freshservice_instance.id,
        previous_module_configuration: 'TicketStatusChoiceConfiguration',
        previous_ui_module_configuration: nil
      },
      {
        module_name: 'BusinessRule',
        module_config_name: 'ProblemBusinessRuleConfiguration',
        instance_service_id: freshservice_remote_instance.id,
        previous_module_configuration: 'ServiceRequestBusinessRuleConfiguration',
        previous_ui_module_configuration: 'ServiceRequestBusinessRuleConfiguration'
      }
    ]

    service_module_arr.each do |service_module|
      previous_module_configuration = service_module[:previous_module_configuration]
      previous_ui_module_configuration = service_module[:previous_ui_module_configuration]
      module_configuration_data = InstanceManagement::Constants::CONFIGURATIONS[service_module[:module_config_name]]

      add_micro_service_module(service_module.except(:previous_module_configuration, :previous_ui_module_configuration), module_configuration_data, previous_module_configuration, previous_ui_module_configuration)
    end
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
      instance_service_module_mapping.status = InstanceServiceModuleMapping.statuses[:inactive]
      instance_service_module_mapping.save!
      Rails.logger.debug "Instance service module mapping  requested condition-> #{instance_service_module_mapping.inspect} \n"
    end
  end
end
