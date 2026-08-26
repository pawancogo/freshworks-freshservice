# frozen_string_literal: true
module InstanceManagement
  class ConfigSetItemBlueprint < ApplicationBlueprint
    view :associated_skeleton do
      fields :config_set_id, :title, :entity_id, :entity_type, :module_type, :entity_api_name, :action_type, :dependency
      field :workspace_api_name, name: :workspace_id
    end

    view :public_index do
      include_view :associated_skeleton
      fields :id, :created_by, :updated_by, :created_at, :updated_at
    end

    view :public_show do
      include_view :associated_skeleton
      field :title
    end

    view :private_config_set_item do
      include_view :associated_skeleton
    end

    view :index_file do
      fields :module_type, :entity_api_name, :title, :action_type, :workspace_api_name
    end

    view :missing_dependencies do
      fields :id, :module_type, :title, :entity_id, :config_set_id
      field :workspace_api_name, name: :workspace_id
      field(:internal_url) { |csi| csi.internal_url }
    end
  end
end
