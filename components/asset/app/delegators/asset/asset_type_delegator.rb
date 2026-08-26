class Asset::AssetTypeDelegator < BaseDelegator

	validate :validate_parent_asset_type_id, if: -> { self[:parent_id] }
	validate :validate_name_uniqueness, if: -> { self[:action] == :create}

	private

		def initialize(record)
			@current_account = Account.current
			super(record)
		end

		def validate_parent_asset_type_id
				parent_asset_type = @current_account.ci_types.find_by(id: self[:parent_id])
				if parent_asset_type.nil? || (parent_asset_type && parent_asset_type.disabled?)
					error_msg = parent_asset_type.present? ? "parent asset type is disabled" : "invalid parent asset type id"
					errors.add(:parent_id, error_msg, asset_type: self[:parent_id])
				end
			end

			def validate_name_uniqueness
				if self[:name] && @current_account.ci_types.find_by(name: self[:name]).present?
					errors.add(:name, "not unique", asset_type: self[:name])
				end
			end

end
