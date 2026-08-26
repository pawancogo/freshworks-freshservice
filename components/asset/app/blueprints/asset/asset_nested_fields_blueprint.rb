class Asset::AssetNestedFieldsBlueprint < ApplicationBlueprint

	view :associated_skeleton do
		exclude :id
		fields :name, :label, :level
	end

end
