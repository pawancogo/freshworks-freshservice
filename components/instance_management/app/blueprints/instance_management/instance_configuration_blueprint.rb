# frozen_string_literal: true
module InstanceManagement
  class InstanceConfigurationBlueprint < ApplicationBlueprint
    view :associated_skeleton do
      fields :title, :entity_api_name, :module_type, :created_at, :updated_at, :created_by, :updated_by
      field(:workspace_id) { |m| m.workspace.display_id }
    end

    view :public_index do
      include_view :associated_skeleton
      fields :id
      field(:title) { |ic| ic.configuration_label }
      field(:config_set_item_id) { |m| m.respond_to?(:config_set_item_id) ? m.config_set_item_id : nil }
      field(:selected) { |m| (m.respond_to?(:config_set_item_id) && m.config_set_item_id.present?) ? true : false }
      field(:parent_title) { |m| m.respond_to?(:parent_title) ? m.parent_title : nil }
      field(:internal_url) { |ic| ic.internal_url }
    end

    view :public_show do
      include_view :associated_skeleton
    end

    view :test_dependencies do
      fields :workspace_api_name, :entity_id, :entity_api_name, :entity_type, :module_type, :title, :parent_entity_api_name, :parent_ws_api_name, :parent_module_type, :visible
    end

    view :configuration_types do
      fields :module_type, :module_group, :sub_group, :module_label, :group_label, :sub_group_label, :global, :local, :reorderable, :visible, :flag_restricted, :feature_restricted, :banner_label
    end

    view :references do
      fields :workspace_api_name, :entity_id, :entity_api_name, :entity_type, :module_type
      field(:title) { |ic| ic.configuration_label }
      field(:internal_url) { |csi| csi.internal_url }
    end
  end
end
