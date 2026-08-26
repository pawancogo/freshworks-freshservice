class OnboardSubflowInSandbox < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    add_subflow_module
  end

  def self.down
    remove_subflow_associations
    InstanceServiceModuleMapping.where(module_config_name: %w(TicketSubflowConfiguration ChangeSubflowConfiguration ProblemSubflowConfiguration ReleaseSubflowConfiguration IttaskSubflowConfiguration))&.destroy_all
  end

  def self.remove_subflow_associations
    ActiveRecord::Base.transaction do
      subflow_configuration = InstanceServiceModuleMapping.find_by(module_config_name: 'TicketSubflowConfiguration')
      old_configuration = InstanceServiceModuleMapping.find_by(prev_module_config: 'IttaskSubflowConfiguration')
      if old_configuration.present?
        old_configuration.prev_module_config =  subflow_configuration.prev_module_config
        old_configuration.save!
      end

      old_ui_configuration = InstanceServiceModuleMapping.find_by(prev_ui_module_config: 'IttaskSubflowConfiguration')
      if old_ui_configuration.present?
        old_ui_configuration.prev_ui_module_config = subflow_configuration.prev_ui_module_config
        old_ui_configuration.save!
      end
    end
  end

  def self.add_subflow_module
    service_name = 'Freshservice'
    instance_service = InstanceService.find_by(name: service_name)

    service_module_hash = {
      module_name: 'Workflow::WfBase',
      module_config_name: 'SubflowConfiguration',
      instance_service_id: instance_service.id
    }
    previous_module_configuration = %w(StateFlowConfiguration TicketSubflowConfiguration ChangeSubflowConfiguration ProblemSubflowConfiguration ReleaseSubflowConfiguration)
    previous_ui_module_configuration = %w(DocumentTemplateConfiguration TicketSubflowConfiguration ChangeSubflowConfiguration ProblemSubflowConfiguration ReleaseSubflowConfiguration)
    module_name = %w(Workflow::WfBase Workflow::WfBase Workflow::WfBase Workflow::WfBase Itil::ItTask)
    module_configuration = %w(TicketSubflowConfiguration ChangeSubflowConfiguration ProblemSubflowConfiguration ReleaseSubflowConfiguration IttaskSubflowConfiguration)
    module_configuration_data = InstanceManagement::Constants::CONFIGURATIONS['SubflowConfiguration']
    ActiveRecord::Base.transaction do
      5.times do |i|
        service_module_hash = {
          module_name: module_name[i],
          module_config_name: module_configuration[i],
          instance_service_id: instance_service.id
        }
        module_configuration_data = InstanceManagement::Constants::CONFIGURATIONS[module_configuration[i]]
        add_micro_service_module(service_module_hash, module_configuration_data, previous_module_configuration[i], previous_ui_module_configuration[i])
      end
    end
  end

  def self.add_micro_service_module(service_module_hash, module_configuration_data, previous_module_configuration, previous_ui_module_configuration)
    old_configuration = InstanceServiceModuleMapping.find_by(prev_module_config: previous_module_configuration)
    if old_configuration.present?
      old_configuration.prev_module_config = service_module_hash[:module_config_name]
      old_configuration.save!
    end

    old_ui_configuration = InstanceServiceModuleMapping.find_by(prev_ui_module_config: previous_ui_module_configuration)
    if old_ui_configuration.present?
      old_ui_configuration.prev_ui_module_config = service_module_hash[:module_config_name]
      old_ui_configuration.save!
    end

    instance_service_module_mapping = InstanceServiceModuleMapping.find_or_create_by(service_module_hash)
    instance_service_module_mapping.prev_module_config = previous_module_configuration
    instance_service_module_mapping.module_config_data = module_configuration_data
    instance_service_module_mapping.prev_ui_module_config = previous_ui_module_configuration
    instance_service_module_mapping.status = InstanceServiceModuleMapping.statuses[:active]
    instance_service_module_mapping.save!
    Rails.logger.debug "Instance service module mapping  requested condition-> #{instance_service_module_mapping.inspect} \n"
  end
end