class Cmdb::BlacklistedSoftware < ApplicationRecord
	self.table_name = 'cmdb_blacklisted_software'

	serialize :software_data_set

	belongs_to_account
end