workspace_id = Current.workspace_creation_seeding[:workspace_id]
if workspace_id.to_i == Workspace::PRIMARY_WORKSPACE_DISPLAY_ID && !Workspace.current.try(:cloned_workspace?)
	account = Account.current
	user = account.users.find_by(email: Helpdesk::EMAIL[:default_requester_email])
  	config_items = account.config_items.where(name: ["Andrea's Laptop", "Dell Monitor", "Logitech Mouse"])

	ci_types_mapper = account.ci_types.where(label: ['Laptop', 'Monitor', 'Consumable']).pluck(:label, :id).to_h
	itil_products_mapper = account.itil_products.where(name: ['Apple MacBook Air 13', 'Dell 22-inch Monitor', 'Logitech M705 Wireless Mouse']).pluck(:name, :id).to_h
	itil_vendors_mapper = account.itil_vendors.where(name: ['Apple', 'Dell', 'Logitech']).pluck(:name, :id).to_h

	def self.ci_data
		[
			{
				name: "Andrea's Laptop", ci_type: "Laptop", set_user: true, impact: Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:medium], end_of_life: Time.zone.today + 3.years,
				level_0_fields: { default_product: "Apple MacBook Air 13", default_vendor: "Apple", default_cost: 1099, default_asset_state: Cmdb::CmdbHelper::IN_USE, default_acquisition_date: Time.zone.now, default_warranty_expiry_date: Time.zone.now + 3.years, default_serial_number: "FRSHW1234" },
				level_1_fields: { default_os: "Mac", default_os_version: "OS X", default_os_service_pack: "10.13.5", default_memory: 16, default_disk_space: 512, default_cpu_speed: 2.2, default_cpu_core_count: 4, default_mac_address: "1g:23:57:1d:c2:e7", default_computer_ip_address: "192.168.55.254" }
			},
			{
				name: "Dell Monitor", ci_type: "Monitor", impact: Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low], end_of_life: Time.zone.today + 5.years,
				level_0_fields: { default_product: "Dell 22-inch Monitor", default_vendor: "Dell", default_cost: 87.50, default_asset_state: Cmdb::CmdbHelper::IN_STOCK, default_acquisition_date: Time.zone.now, default_warranty_expiry_date: Time.zone.now + 1.year, default_serial_number: "DH21239TAT126" },
				level_1_fields: {}
			},
			{
				name: "Logitech Mouse", ci_type: "Consumable", impact: Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low], end_of_life: Time.zone.today + 4.years,
				level_0_fields: { default_product: "Logitech M705 Wireless Mouse", default_vendor: "Logitech", default_asset_state: Cmdb::CmdbHelper::IN_STOCK, default_quantity: 50 },
				level_1_fields: {}
			}
		]
	end

	Cmdb::ConfigItem.seed_many(:account_id, :name,
		ci_data.map do |ci|
			{
				account_id: account.id,
				user_id: ci[:set_user] ? user.try(:id) : nil,
				ci_type_id: ci_types_mapper[ci[:ci_type]],
				name: ci[:name],
				end_of_life: ci[:end_of_life],
				impact: ci[:impact],
				author: user,
				workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
			}
		end
	)

	Cmdb::CiLevel_0Field.seed_many(:account_id, :config_item_id,
		ci_data.map do |ci|
			config_item = config_items.detect { |item| item.name.eql?(ci[:name]) }
			level0_data = {
				config_item_id: config_item.id,
				account_id: account.id
			}
			config_item.ci_type.root.ci_type_fields.each do |field|
				case field.field_type.to_sym
				when :default_product
					field_value = itil_products_mapper[ci[:level_0_fields][field.field_type.to_sym]]
				when :default_vendor
					field_value = itil_vendors_mapper[ci[:level_0_fields][field.field_type.to_sym]]
				else
					field_value = ci[:level_0_fields][field.field_type.to_sym]
				end
				level0_data[field.column_name.to_sym] = field_value
			end
			level0_data
		end
	)

	Cmdb::CiLevel_1Field.seed_many(:account_id, :config_item_id,
		ci_data.map do |ci|
			config_item = config_items.detect { |item| item.name.eql?(ci[:name]) }
			level1_data = {
				config_item_id: config_item.id,
				account_id: account.id
			}
			config_item.ci_type.path[1]&.ci_type_fields.each do |field|
				level1_data[field.column_name.to_sym] = ci[:level_1_fields][field.field_type.to_sym]
			end
			level1_data
		end
	)
end
