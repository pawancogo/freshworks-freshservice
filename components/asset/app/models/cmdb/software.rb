class Cmdb::Software < ApplicationRecord
	self.table_name = 'cmdb_software'
	self.primary_key = :id

	serialize :software_data_set

	belongs_to_account
	belongs_to :config_item, :class_name => "Cmdb::ConfigItem"
end
