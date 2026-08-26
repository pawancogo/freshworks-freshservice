module Asset::AssetTypeConstants

	FIELDS = %w(name description).freeze
	CREATE_FIELDS =  (%w( parent_asset_type_id ) | FIELDS).freeze
	UPDATE_FIELDS =  (%w( visible ) | FIELDS).freeze
	FIELD_MAPPINGS = { parent_id: :parent_asset_type_id, label: :name, disabled: :visible }.freeze
	ORDER_BY_FIELDS = %w(created_at updated_at).freeze

end
