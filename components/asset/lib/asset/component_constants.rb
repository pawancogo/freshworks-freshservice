module Asset::ComponentConstants
	COMP_CONFIG = {
		:processor => {
			:label => "Processor",
			:id => 1,
			:ref_ids => [Cmdb::CmdbConstants::CI_TYPES[:computer]],
			:fields => {
				:manufacturer => "Manufacturer", 
				:cpu_speed => "CPU Speed", 
				:no_of_cores => "No of Cores", 
				:model => "Model",
				:socket => "Sockets", 
				:cores_per_socket => "Cores per socket", 
				:logical_processor => "Logical processors",
				:hyperthread => "Hyperthread"
			},
			:required => [:manufacturer, :model, :cpu_speed]
		},
		:memory => {
			:label => "Memory",
			:id => 2,
			:ref_ids => [Cmdb::CmdbConstants::CI_TYPES[:computer]],
			:fields => {
				:socket => "Socket", 
				:capacity => "Capacity", 
				:module_tag => "Module Tag", 
				:memory_type => "Memory Type", 
				:model => "Model", 
				:manufacturer => "Manufacturer", 
				:speed => "Speed"
			},
			:required => [:manufacturer, :capacity, :model, :speed, :socket]
		},
		:network_adapter => {
			:label => "Network Adapter",
			:id => 3,
			:ref_ids => [Cmdb::CmdbConstants::CI_TYPES[:computer]],
			:fields => {
				:ip_addr => "IP Address", 
				:mac_address => "MAC Address", 
				:nic => "NIC", 
				:default_gateway => "Default Gateway", 
				:network => "Network", 
				:subnet_mask => "SubNet Mask", 
				:dhcp_enabled => "DHCP Enabled", 
				:dhcp_server => "DHCP Server", 
				:manufacturer => "Manufacturer",
				:model => "Model", 
				:speed => "Speed"
			},
			:required => [:manufacturer, :model, :mac_address, :ip_addr]
		},
		:hard_disk => {
			:label => "Hard Disk",
			:id => 4,
			:ref_ids => [Cmdb::CmdbConstants::CI_TYPES[:computer]],
			:fields => {
				:model => "Model", 
				:capacity => "Capacity (in GB)", 
				:manufacturer => "Manufacturer", 
				:rpm => "RPM"
			},
			:required => [:capacity, :model]
		},
		:logical_drive => {
			:label => "Logical Drive",
			:id => 5,
			:ref_ids => [Cmdb::CmdbConstants::CI_TYPES[:computer]],
			:fields => {
				:drive_name => "Drive Name", 
				:drive_type => "Drive Type", 
				:file_type => "File Type", 
				:capacity => "Capacity", 
				:free_space => "Free Space", 
				:drive_usage => "Drive Usage(in %)",
				:mount_point => "Mount Point"
			},
			:required => [:drive_name], 
			:except => [:drive_name], 
			:hidden => [:drive_usage]
		},
		:datastore => {
			:label => "Datastore",
			:id => 6,
			:ref_ids => [Cmdb::CmdbConstants::CI_TYPES[:computer]],
			:fields => {
				:name => "Name", 
				:type => "Type", 
				:capacity => "Capacity", 
				:freespace => "Free Space", 
				:location => "Location"
			},
			:required => [:name, :capacity]
		},
		:interface => {
			:label => "Interface",
			:id => 7,
			:ref_ids => [
				Cmdb::CmdbConstants::CI_TYPES[:printer], 
				Cmdb::CmdbConstants::CI_TYPES[:router], 
				Cmdb::CmdbConstants::CI_TYPES[:switch],
				Cmdb::CmdbConstants::CI_TYPES[:access_point],
				Cmdb::CmdbConstants::CI_TYPES[:firewall],
				Cmdb::CmdbConstants::CI_TYPES[:scanner],
			],
			:fields => {
				:name => "Name",
				:mac_address => "Mac Address",
				:speed => "Speed",
				:type => "Type",
				:admin_status => "Admin Status",
				:operator_status => "Operator Status"
			},
			:required => [:name, :type]
		},
		:input_unit => {
			:label => "Input Units",
			:id => 8,
			:ref_ids => [Cmdb::CmdbConstants::CI_TYPES[:printer]],
			:fields => {
				:name => "Name",
				:type => "Type",
				:max_capacity => "Maximum Capacity",
				:current_level => "Current Level"
				},
			:required => [:name, :type]
		},
		:output_unit => {
			:label => "Output Units",
			:id => 9,
			:ref_ids => [Cmdb::CmdbConstants::CI_TYPES[:printer]],
			:fields => {
				:name => "Name",
				:type => "Type",
				:max_capacity => "Maximum Capacity",
				:current_level => "Current Level"
			},
			:required => [:name, :type]
		},
		:marker_supply_unit => {
			:label => "Marker Supply Units",
			:id => 10,
			:ref_ids => [Cmdb::CmdbConstants::CI_TYPES[:printer]],
			:fields => {
				:name => "Name",
				:type => "Type",
				:max_capacity => "Maximum Capacity",
				:current_level => "Current Level"
			},
			:required => [:name, :type]
		}
	}
	COMP_KEY_BY_TYPE, COMP_KEY_BY_REF_ID, COMP_LABEL_BY_ID = {}, {}, {}
	COMP_CONFIG.each do |comp_key,comp_hash|
		COMP_KEY_BY_TYPE[comp_hash[:id]] = comp_key
		COMP_LABEL_BY_ID[comp_hash[:id]] = comp_hash[:label]
		comp_hash[:ref_ids].each{ |ref_id| (COMP_KEY_BY_REF_ID[ref_id] ||= []) << comp_key } 
	end
	COMP_FIELDS_BY_TYPE = COMP_CONFIG.each_with_object({}) { |(_k, v), h| h[v[:label]] = v[:fields].keys }
	REQ_COMP_FIELDS_BY_TYPE = COMP_CONFIG.each_with_object({}) { |(_k, v), h| h[v[:label]] = v[:required] }
	COMP_TYPES_BY_REF_ID = COMP_CONFIG.each_with_object({}) { |(_k, v), h| h[v[:label]] = v[:ref_ids] }
	CONFIG_REF_IDS = COMP_KEY_BY_REF_ID.keys

	#The cmdb_component yaml will have mappings between number and value represented in an array, where position+1 is the number to be mapped. 
	#For example, Mapping between type number to string, Admin status and Operator status.
	#Interfaces mappings has been taken from http://www.net-snmp.org/docs/mibs/interfaces.html
	YAML.load_file("#{Rails.root}/config/cmdb_component.yml").each { |k, v| Asset::ComponentConstants.const_set(k, v.freeze) }
end
