# UpdateHasDependencyForCatalogCategoryConfiguration

class UpdateHasDependencyForCatalogCategoryConfiguration < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    module_config_name = 'CatalogCategoryConfiguration'
    ActiveRecord::Base.transaction do
      configuration = InstanceServiceModuleMapping.find_by(module_config_name: module_config_name)
      if configuration.present?
        module_config_data = configuration.module_config_data || {}
        module_config_data.delete('dependency')
        module_config_data['has_dependency'] = true
        configuration.save!
      end
    end
  end

  def self.down
    # Reverse the change: remove has_dependency and restore dependency = true
    module_config_name = 'CatalogCategoryConfiguration'
    ActiveRecord::Base.transaction do
      configuration = InstanceServiceModuleMapping.find_by(module_config_name: module_config_name)
      if configuration.present?
        module_config_data = configuration.module_config_data || {}
        module_config_data.delete('has_dependency')
        module_config_data['dependency'] = true
        configuration.save!
      end
    end
  end
end

