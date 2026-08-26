class UpdateDependencyCatalogCategoryConfiguration < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    add_dependency_for_catalog_category_configuration
  end

  def self.down
    remove_dependency_for_catalog_category_configuration
  end

  def self.add_dependency_for_catalog_category_configuration
    module_config_name = 'CatalogCategoryConfiguration'
    ActiveRecord::Base.transaction do
      configuration = InstanceServiceModuleMapping.find_by(module_config_name: module_config_name)
      if configuration.present?
        module_config_data = configuration.module_config_data || {}
        module_config_data['dependency'] = true
        module_config_data['intra_dependent'] = true
        configuration.save!
      end
    end
  end

  def self.remove_dependency_for_catalog_category_configuration
    module_config_name = 'CatalogCategoryConfiguration'
    ActiveRecord::Base.transaction do
      configuration = InstanceServiceModuleMapping.find_by(module_config_name: module_config_name)
      if configuration.present?
        module_config_data = configuration.module_config_data || {}
        module_config_data.delete('dependency')
        module_config_data.delete('intra_dependent')
        configuration.save!
      end
    end
  end
end
