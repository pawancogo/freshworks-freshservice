class Cmdb::CiLevel_4Field < ApplicationRecord

	include Itil::SaveModelChanges

	self.table_name = "cmdb_ci_level_4_fields"
	self.primary_key = :id

	belongs_to_account
	belongs_to :config_item,:class_name => "Cmdb::ConfigItem"

end
