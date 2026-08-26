# frozen_string_literal: true
module InstanceManagement
  class ConfigSetBlueprint < ApplicationBlueprint
    view :associated_skeleton do
      fields :name, :description, :target_account_id, :target_workspace_id, :status, :created_at, :updated_at, :updated_by, :target_account_name
      association :target_workspace, blueprint: ::WorkspaceBlueprint, view: :basic
    end

    view :public_index do
      fields :id, :operation_type
      include_view :associated_skeleton
    end

    view :public_show do
      fields :operation_type
      include_view :associated_skeleton
    end

    view :config_items_meta do
      fields :module_type, :count, :module_group, :module_label, :group_label, :sub_group, :sub_group_label, :flag_restricted, :feature_restricted
    end

    view :config_set_items do
      fields :id, :status, :module_type, :entity_api_name, :action_type
      field(:title) { |csi| csi.configuration_label }
      field(:validation_message) { |m| config_set_item_comment(m) }
      field(:workspace_id) { |m| m.config_set.workspace.display_id }
      field(:internal_url) { |csi| csi.internal_url }
    end

    view :private_config_set_items do
      include_view :associated_skeleton
      association :config_set_items, blueprint: InstanceManagement::ConfigSetItemBlueprint, view: :private_config_set_item
    end

    view :index_file do
      fields :name, :description, :source_instance_id, :target_instance_id, :source_account_id, :target_account_id, :target_workspace_id
      field :export_path, name: :path
      association :config_set_items, blueprint: ConfigSetItemBlueprint, view: :index_file
    end

    view :sync_history do
      fields :id, :name, :updated_at, :status
      field :updated_by, name: :synced_by
      field(:source_instance_name) { |m| m.source_cloned_instance.name }
    end

    def self.config_set_item_comment(config_set_item)
      return if config_set_item.validation_message.blank?
      return export_config_set_item_comment(config_set_item) if config_set_item.config_set.export_set?
      return config_set_item.validation_message if config_set_item.validation_failed?
      placeholder_txt = config_set_item.validation_message.eql?('saved_as_draft') ? config_set_item.validation_message : config_set_item.status
      I18n.t("activerecord.errors.models.instance_management/config_set.#{placeholder_txt}")
    end

    def self.export_config_set_item_comment(config_set_item)
      I18n.t("activerecord.errors.models.instance_management/config_set.#{config_set_item.validation_message}")
    end
  end
end
