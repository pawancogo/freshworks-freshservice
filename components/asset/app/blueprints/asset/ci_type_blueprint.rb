class Asset::CiTypeBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    fields :name, :label, :root_id, :ref_id
  end
  view :central_heavy_fields do	
  	fields :description, :parent_ci_type, :is_default, :ancestry_depth, :ref_id, :disabled
  end
  view :skeleton do
    field :ancestry
  end

  view :associated_catalog_item do
    fields :id, :name, :label
    field :is_consumable?, name: :is_consumable
  end

  view :summary do
    fields :id, :label
  end
  view :public_api_index do
    field :id
    field :label, name: :name
    field :parent_ci_type, name: :parent_asset_type_id
    field :visible do |obj|
      !obj.disabled
    end
    fields :description, :created_at, :updated_at
  end

  view :mkp_api_index do
    include_view :public_api_index
    field :name, name: :default_name
  end

  view :config_export do
    fields :name, :label, :description, :is_default, :disabled, :ref_id
    field :parent_ci_type_api_name do |obj|
      obj.parent&.api_name
    end
    field :ancestors do |obj|
      obj.ancestors.map(&:api_name)
    end
  end

  view :config_dependencies do
    association :parent, blueprint: InstanceManagement::EntityDependencyBlueprint
    transform InstanceManagement::DependencyTransformer
  end
end
