class Asset::NestedFieldBlueprint < ApplicationBlueprint	
	view :associated_skeleton do	
		fields :name, :label, :ci_type_field_id	
	end	
	view :central_heavy_fields do
		field :table_level do |obj|
      		Cmdb::CmdbConstants::TABLE_NAME_TO_LEVEL[obj.table_name]
    	end	
		fields :description, :column_name, :level, :deleted, :ci_type_id
	end

  view :central_associations do
    association :ci_type, blueprint: Asset::CiTypeBlueprint, view: :associated_skeleton
  end

	view :config_export do
		fields :name, :label, :description, :level, :deleted, :api_name
	end
end 	
