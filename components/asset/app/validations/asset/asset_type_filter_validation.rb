class Asset::AssetTypeFilterValidation < FilterValidation

	attr_accessor :label, :parent_id, :description, :created_at

	validates :label, required: true, if: -> { @action == "create" }
	validates :label, data_type: { rules: String, allow_nil: false }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }
	validates :parent_id, custom_numericality: { allow_nil: false, only_integer: true }
	validates :description, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
	validate :validate_created_at, if: -> { created_at.present? }

end
