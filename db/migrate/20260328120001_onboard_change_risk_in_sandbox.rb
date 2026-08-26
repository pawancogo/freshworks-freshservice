# frozen_string_literal: true

class OnboardChangeRiskInSandbox < ActiveRecord::Migration[6.1]
  shard :none

  MODULE_CONFIG_NAMES = %w[
    ChangeRiskProfileConfiguration
    ChangeRiskPolicyConfiguration
  ].freeze

  def up
    add_change_risk_modules
  end

  def down
    ActiveRecord::Base.transaction do
      remove_change_risk_modules
      InstanceServiceModuleMapping.where(module_config_name: MODULE_CONFIG_NAMES).destroy_all
    end
  end

  class << self
    def module_configuration_data_for(module_config_name)
      data = InstanceManagement::Constants::CONFIGURATIONS[module_config_name]
      raise ArgumentError, "Unknown module_config_name: #{module_config_name}" unless data.is_a?(Hash)

      data.deep_dup
    end

    def remove_change_risk_modules
      ActiveRecord::Base.transaction do
        MODULE_CONFIG_NAMES.reverse_each do |config_name|
          remove_module_from_chain(config_name)
        end
      end
    end

    def remove_module_from_chain(module_config_name)
      mapping = InstanceServiceModuleMapping.find_by(module_config_name: module_config_name)
      return if mapping.blank?

      old_configuration = InstanceServiceModuleMapping.find_by(prev_module_config: module_config_name)
      if old_configuration.present?
        old_configuration.prev_module_config = mapping.prev_module_config
        old_configuration.save!
      end

      old_ui_configuration = InstanceServiceModuleMapping.find_by(prev_ui_module_config: module_config_name)
      if old_ui_configuration.present?
        old_ui_configuration.prev_ui_module_config = mapping.prev_ui_module_config
        old_ui_configuration.save!
      end
    end

    def add_change_risk_modules
      freshservice = InstanceService.find_by(name: 'Freshservice')
      raise ActiveRecord::RecordNotFound, 'InstanceService Freshservice not found' if freshservice.blank?

      remote = InstanceService.find_by(name: 'FreshserviceRemote')
      if remote.blank?
        remote = InstanceService.find_or_initialize_by(name: 'FreshserviceRemote')
        remote.host_url = freshservice.host_url
        remote.is_remote = true
        remote.verified = true
        remote.save!
      end

      add_micro_service_module(
        {
          module_name: 'RiskProfiles::RiskProfile',
          module_config_name: 'ChangeRiskProfileConfiguration',
          instance_service_id: remote.id
        },
        module_configuration_data_for('ChangeRiskProfileConfiguration'),
        'ChangeBusinessRuleConfiguration'
      )

      add_micro_service_module(
        {
          module_name: 'Policy::Change::RiskPolicy',
          module_config_name: 'ChangeRiskPolicyConfiguration',
          instance_service_id: remote.id
        },
        module_configuration_data_for('ChangeRiskPolicyConfiguration'),
        'ChangeRiskProfileConfiguration'
      )
    end

    def add_micro_service_module(service_module_hash, module_configuration_data, previous_module_configuration)
      raise ArgumentError, 'module_configuration_data must be a Hash' unless module_configuration_data.is_a?(Hash)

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
        instance_service_module_mapping.prev_ui_module_config = previous_module_configuration

        full_config = module_configuration_data.deep_stringify_keys
        instance_service_module_mapping.module_config_data = full_config
        instance_service_module_mapping.status = InstanceServiceModuleMapping.statuses[:active]
        instance_service_module_mapping.save!
        Rails.logger.debug "Instance service module mapping change risk -> #{instance_service_module_mapping.inspect} \n"
      end
    end
  end

  def add_change_risk_modules
    self.class.add_change_risk_modules
  end

  def remove_change_risk_modules
    self.class.remove_change_risk_modules
  end
end
