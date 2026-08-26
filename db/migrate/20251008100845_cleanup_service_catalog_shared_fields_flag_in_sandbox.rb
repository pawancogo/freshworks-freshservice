# frozen_string_literal: true
class CleanupServiceCatalogSharedFieldsFlagInSandbox < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    clean_shared_fields_flag_in_config
  end

  def self.down
    add_shared_fields_flag_in_config
  end

  def self.clean_shared_fields_flag_in_config
    module_config_name = 'ServiceCatalogSharedFieldConfiguration'
    ActiveRecord::Base.transaction do
      shared_field_configuration = InstanceServiceModuleMapping.find_by(module_config_name: module_config_name)
      if shared_field_configuration.present?
        config_data = shared_field_configuration.module_config_data || {}
        config_data.delete('flags_required')
        shared_field_configuration.module_config_data = config_data
        shared_field_configuration.save!
      end
    end
  end

  def self.add_shared_fields_flag_in_config
    module_config_name = 'ServiceCatalogSharedFieldConfiguration'
    ActiveRecord::Base.transaction do
      shared_field_configuration = InstanceServiceModuleMapping.find_by(module_config_name: module_config_name)
      if shared_field_configuration.present?
        config_data = shared_field_configuration.module_config_data || {}
        config_data['flags_required'] = %w(itsm_shared_fields_for_sr)
        shared_field_configuration.module_config_data = config_data
        shared_field_configuration.save!
      end
    end
  end
end
