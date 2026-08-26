class Cmdb::Component < ApplicationRecord
	self.table_name = 'cmdb_components'
	self.primary_key = :id
	
	include Asset::ComponentConstants
	
	serialize :data_set

	belongs_to_account
	belongs_to :config_item, :class_name => "Cmdb::ConfigItem"

	attr_accessor :data_set_attr, :from_discovery

	after_commit :update_ci_level_fields, on: [:create, :update, :destroy], unless: -> { RequestStore.read(:discovery_author).eql?(Cmdb::CmdbHelper::AUTHORS_LABEL[Cmdb::CmdbHelper::DEVICE_42_AUTHOR]) }

	PROCESSOR_FIELDS = {"default_cpu_speed" => "cpu_speed", "default_cpu_core_count" => "no_of_cores"}.freeze
	MAC_ADDRESS_FIELD = {"default_mac_address" => "mac_address"}.freeze
	LOGICAL_DRIVE_FIELD = {"default_disk_space" => "disk_space"}.freeze 
	MEMORY = {"default_memory" => "total_physical_memory"}.freeze 

	def config_key
		COMP_KEY_BY_TYPE[self.component_type]
	end

	def config
		@config ||= COMP_CONFIG[self.config_key]
	end

	def label
		@label ||= self.config[:label]
	end

	def ci_type
		self.config_item.ci_type
	end

	def data_set_attr=value
		create_data_set(value)
	end

	def disk_space
		capacity = 0.0
		self.data_set.values.each {|v| capacity += v["capacity"].to_f if v["drive_type"].eql?('Local')} unless self.data_set.blank? 
		capacity
	end

	%W(cpu_speed mac_address).each do |property|
		define_method(property) do 
			self.data_set.first[1][property] unless self.data_set.blank?
		end
	end

	def no_of_cores
		no_of_cores = 0
		self.data_set.each { |key,value| no_of_cores += value["no_of_cores"].to_i } if self.data_set.present?
		no_of_cores.to_s
	end

	def total_physical_memory
		memory = 0.0
		self.data_set.values.each {|v| memory += v["capacity"].to_f } if self.data_set.present?
		memory
	end

	private

		def create_data_set data_set_value
			required = self.config[:required]
			if data_set_value.is_a?(Array) # as components from probe will be an array
				self.data_set = nil unless data_set_value.blank?
				data_set_value.each_with_index do |data_attr,i|
					name = required.collect {|r| data_attr[r.to_s]}.join('-')+ "_#{i}"
					# self.data_set.delete(name) if self.data_set
					self.data_set = get_data_set(name, data_attr)
				end
			elsif ParamsHelper.hash_like?(data_set_value)
				name = required.collect {|r| data_set_value[r]}.join('-')
				self.data_set = get_data_set(name, data_set_value)
			end
		end

		def get_data_set(name, data_attr)
			self.data_set ? self.data_set.merge({name => data_attr}) : {name => data_attr}
		end

	protected

		def update_ci_level_fields
			unless from_discovery
				begin
					updated = case self.config_key
						when :processor
							populate_level_fields(PROCESSOR_FIELDS)
						when :network_adapter, :interface
							populate_level_fields(MAC_ADDRESS_FIELD)
						when :logical_drive 
							capacity = self.disk_space
							populate_level_fields(LOGICAL_DRIVE_FIELD)
						when :memory
							populate_level_fields(MEMORY)
					end
					updated ? config_item.send_to_esv2_and_central : nil
				rescue => e
					Rails.logger.error "Error while updating ci level field properties from components: { account_id: #{@account.id}, error: #{e.message}"
				end
			end
		end

		def populate_level_fields(component_specific_fields)
			fields = account.find_ci_field_types(self.ci_type, component_specific_fields.keys)
			table_name = "#{fields.first.table_name.singularize}"
			level_object = self.config_item.send(table_name)|| self.config_item.send("build_#{table_name}")
			fields.each { |field| level_object.send("#{field.column_name}=", send(component_specific_fields[field.field_type])) }
			level_object.save!
		end
end
