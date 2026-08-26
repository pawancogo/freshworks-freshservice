class Cmdb::CiLevel_3Field < ApplicationRecord

	include Itil::SaveModelChanges

	self.table_name = "cmdb_ci_level_3_fields"
	self.primary_key = :id

	belongs_to_account
	belongs_to :config_item,:class_name => "Cmdb::ConfigItem"

  def self.compute_vcenter_vm_bios_uuid_field
    :string_ci_06
  end

  def self.compute_vcenter_vm_bios_uuid_table_column
    'cmdb_ci_level_3_fields.string_ci_06'
  end

  def self.compute_vcenter_host_bios_uuid_table_column
    "#{table_name}.string_ci_10"
  end

  def self.compute_vcenter_host_bios_uuid_field
    'string_ci_10'
  end
end
