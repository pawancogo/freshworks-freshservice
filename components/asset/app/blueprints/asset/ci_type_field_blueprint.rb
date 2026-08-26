class Asset::CiTypeFieldBlueprint < ApplicationBlueprint	
	view :associated_skeleton do	
		fields :name, :label, :ci_type_id	
	end	

  view :central_heavy_fields do
    field :table_level do |obj|
      Cmdb::CmdbConstants::TABLE_NAME_TO_LEVEL[obj.table_name]
    end
    fields :description, :field_options
  end

  view :central_skeleton do
    field :is_default_field?, name: :default
    fields :active, :field_type, :position, :required, :column_name, :col_type, :deleted, :is_unique
  end

  view :central_associations do
    association :ci_type, blueprint: Asset::CiTypeBlueprint, view: :associated_skeleton
  end

  view :config_export do
    fields :name, :label, :description, :active, :field_type, :required, :field_options, :is_unique, :deleted, :col_type, :table_name, :column_name, :nested_choices_hash
    field :ci_type_api_name do |obj|
      obj.ci_type&.api_name
    end
    field :col_type, name: :type
    field :field_choices_with_api_names, name: :choices
    field :ci_type_ancestors do |obj|
      obj.ci_type&.ancestors&.map(&:api_name)
    end
    association :nested_fields, name: :levels, blueprint: Asset::NestedFieldBlueprint, view: :config_export
  end

  view :config_dependencies do
    association :ci_type, blueprint: InstanceManagement::EntityDependencyBlueprint
    transform InstanceManagement::DependencyTransformer
  end
end
