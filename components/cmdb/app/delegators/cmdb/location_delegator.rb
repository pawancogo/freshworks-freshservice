class Cmdb::LocationDelegator < BaseDelegator
	attr_accessor :parent_id

	validate :validate_parent_location_id, if: -> { self[:parent_id] }

	private

		def initialize(record)
			@current_account = Account.current
			super(record)
		end

		def validate_parent_location_id
				return if @current_account.cmdb_locations.exists?(id: self[:parent_id])
				errors.add(:parent_id, :location, location: self[:parent_id])
			end

end
