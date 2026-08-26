class Cmdb::VirtualMachine < ApplicationRecord

	self.table_name = 'cmdb_virtual_machines'

	serialize :data_set

	belongs_to_account
	belongs_to :config_item, :class_name => "Cmdb::ConfigItem"

	attr_accessor :data_set_attr

	before_save :create_data_set, if: :data_set_attr
	
	VIRTUAL_MACHINE_FIELDS = {
		:common => {:ip => "IP Address", :os => "OS", :uuid => "UUID"},
		:cpu => {:cpu_reservation => "Reservation", :cpu_limit => "Limit", :cpu_shares => "Shares",
		:cpu_level => "Level"},
		:memory => {:memory_reservation => "Reservation", :memory_limit => "Limit",
		:memory_shares => "Shares", :memory_level => "Level"}
		}
		
	def create_data_set
		self.data_set = nil unless self.data_set_attr.blank?
		self.data_set_attr.each do |data_attr|
			name = data_attr["name"]
			self.data_set = self.data_set ? self.data_set.merge!({ name => data_attr }) : {name => data_attr} unless name.nil?
		end
	end

	def vm_count
		self.data_set.size unless self.data_set.blank?
	end
end
