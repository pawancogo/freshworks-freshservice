class Cmdb::ProductDelegator < BaseDelegator
	attr_accessor :ci_type_id, :depreciation_id
	validate :validate_asset_type, if: -> { self[:ci_type_id] }
	validate :validate_depreciation_type, if: -> { self[:depreciation_id] }

	private
		
		def initialize(record)
			@current_account = Account.current
			super(record)
		end

		def validate_asset_type
				ci_type = @current_account.ci_types.find_by(id: self[:ci_type_id])
		 		if ci_type.nil?
	 				errors.add(:ci_type_id, :invalid_ci_type, ci_type: self[:ci_type_id])
	 			elsif !(ci_type.is_hardware? || ci_type.is_consumable?)
	 				errors.add(:ci_type_id, :not_hardware_consumable_ci, ci_type: self[:ci_type_id])
	 			end
	 		end

	 		def validate_depreciation_type
	 			return if @current_account.cmdb_depreciations.exists?(id: self[:depreciation_id])
				errors.add(:depreciation_id, :invalid_depreciation, depreciation: self[:depreciation_id])
	 		end

end
