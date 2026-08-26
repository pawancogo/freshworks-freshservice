# frozen_string_literal: true
module InstanceManagement
  class InstanceConfiguration < ApplicationRecord
    include Workspace::ModelMethods
    include InstanceManagement::CommonHelperMethods

    self.table_name = :instance_configurations
    self.primary_key = :id

    belongs_to_account
    belongs_to :workspace, class_name: '::Workspace', primary_key: :api_name, foreign_key: :workspace_api_name
    has_many :dependencies, class_name: 'InstanceManagement::InstanceConfigurationDependency', inverse_of: :configuration, foreign_key: :configuration_id, dependent: :delete_all
    has_many :references, class_name: 'InstanceManagement::InstanceConfigurationDependency', inverse_of: :dependent_configuration, foreign_key: :dependent_configuration_id, dependent: :delete_all

    has_many :dependent_configurations, class_name: 'InstanceManagement::InstanceConfiguration', through: :dependencies
    has_many :referencing_configurations, class_name: 'InstanceManagement::InstanceConfiguration', through: :references, source: :configuration

    after_destroy_commit :remove_unprocessed_config_set_item

    scope :visible, -> { where(visible: true) }

    def self.get_entity_id_by_api_name(module_type, api_name)
      configuration = InstanceConfiguration.find_by(workspace_api_name: Workspace.current.api_name, module_type: module_type, entity_api_name: api_name)
      configuration&.entity_id
    end

    def self.remove_child_field_configurations(par_api_name, par_ws_api_name, par_module_type, child_module_type)
      ::Utils::TaggedLogger.info("par_api_name = #{par_api_name.inspect} | par_ws_api_name = #{par_ws_api_name.inspect} "\
          "| par_module_type = #{par_module_type.inspect} | child_module_type = #{child_module_type.inspect}", 'RemoveConfig')
      if par_api_name.blank? || par_ws_api_name.blank?
        ::Utils::TaggedLogger.info('message = Field configurations were not deleted due to missing information '\
          "| parent_ws_api_name = #{par_ws_api_name.inspect} | parent_entity_api_name = #{par_api_name.inspect}", self.class.name, 'RemoveConfig', 'CouldNotRemoveFieldConfigs')
        return
      end
      InstanceManagement::InstanceConfiguration.where(parent_entity_api_name: par_api_name,
        parent_ws_api_name: par_ws_api_name,
        parent_module_type: par_module_type,
        module_type: child_module_type).destroy_all
    end

    def referenced_configurations(config_set_id)
      child_configuration_ids = Account.current.instance_configurations.where(parent_entity_api_name: entity_api_name, parent_ws_api_name: workspace_api_name, parent_module_type: module_type).collect(&:id)
      dep_config_ids = [id] + child_configuration_ids
      InstanceManagement::InstanceConfiguration
      .joins('INNER JOIN config_set_items ON ' \
             'instance_configurations.workspace_api_name = config_set_items.workspace_api_name AND ' \
             'instance_configurations.account_id = config_set_items.account_id AND ' \
             'instance_configurations.entity_api_name = config_set_items.entity_api_name AND ' \
             'instance_configurations.module_type = config_set_items.module_type AND ' \
             "config_set_items.config_set_id = #{config_set_id}")
      .includes(:dependencies)
      .where(
        instance_configuration_dependencies: { account_id: Account.current.id, dependent_configuration_id: dep_config_ids }
      )
      .group('instance_configurations.id')
    end

    def parent(instance_config = self)
      parent_config = find_visible_parent(instance_config)
      return if parent_config.blank?
      parent_config.visible ? parent_config : parent(parent_config)
    end

    private

    def find_visible_parent(instance_config)
      InstanceManagement::InstanceConfiguration.find_by(
        entity_api_name: instance_config.parent_entity_api_name,
        workspace_api_name: instance_config.parent_ws_api_name,
        module_type: instance_config.parent_module_type
      )
    end

    def remove_unprocessed_config_set_item
      # Fetch the export config_set items that are in the "not_initiated" state
      Account.current.config_sets.export_set.selective_sync.includes(:config_set_items).where(status: InstanceManagement::ConfigSet.statuses[:not_initiated]).find_each(batch_size: 100) do |config_set|
        # Destroy all associated config_set_items
        config_set.config_set_items.where(entity_api_name: entity_api_name, entity_type: entity_type, module_type: module_type).destroy_all
      end
    end
  end
end
