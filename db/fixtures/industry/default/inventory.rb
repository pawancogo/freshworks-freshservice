# frozen_string_literal: true
def self.account
  Account.current
end

def self.current_user
  User.current
end

def self.product_data
  [
    { name: 'Apple MacBook Air 13', manufacturer: 'Apple', ci_type: 'Laptop' },
    { name: 'Dell 22-inch Monitor', manufacturer: 'Dell', ci_type: 'Monitor' },
    { name: 'Logitech M705 Wireless Mouse', manufacturer: 'Logitech', ci_type: 'Consumable' }
  ]
end

return if account.config_items.exists?

Itil::Product.seed_many(:account_id, :name,
                        product_data.map do |f|
                          {
                            account_id: account.id,
                            name: f[:name],
                            manufacturer: f[:manufacturer],
                            acq_mode: Itil::Product::MODE_KEYS_BY_TOKEN[:both],
                            ci_type_id: account.ci_types.find_by(label: f[:ci_type])&.id
                          }
                        end
)

ci_types_mapper = account.ci_types.where(label: %w[Laptop Monitor Consumable]).pluck(:label, :id).to_h
itil_products_mapper = account.itil_products.where(name: ['Apple MacBook Air 13', 'Dell 22-inch Monitor', 'Logitech M705 Wireless Mouse']).pluck(:name, :id).to_h
itil_vendors_mapper = account.itil_vendors.where(name: %w[Apple Dell Logitech]).pluck(:name, :id).to_h

def self.ci_data
  [
    build_laptop_config_item,
    build_monitor_config_item,
    build_mouse_config_item
  ]
end

def self.build_laptop_config_item
  build_config_item(
    name: 'Apple MacBook Air',
    ci_type: 'Laptop',
    set_user: true,
    impact: Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:medium],
    end_of_life: Time.zone.today + 3.years,
    level_0_fields: {
      default_product: 'Apple MacBook Air 13',
      default_vendor: 'Apple',
      default_cost: 1099,
      default_asset_state: Cmdb::CmdbHelper::IN_USE,
      default_acquisition_date: Time.zone.now,
      default_warranty_expiry_date: Time.zone.now + 3.years,
      default_serial_number: 'FRSHW1234'
    },
    level_1_fields: {
      default_os: 'Mac',
      default_os_version: 'OS X',
      default_os_service_pack: '10.13.5',
      default_memory: 16,
      default_disk_space: 512,
      default_cpu_speed: 2.2,
      default_cpu_core_count: 4,
      default_mac_address: '1g:23:57:1d:c2:e7',
      default_computer_ip_address: '192.168.55.254'
    }
  )
end

def self.build_monitor_config_item
  build_config_item(
    name: 'Dell Monitor',
    ci_type: 'Monitor',
    impact: Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low],
    end_of_life: Time.zone.today + 5.years,
    level_0_fields: {
      default_product: 'Dell 22-inch Monitor',
      default_vendor: 'Dell',
      default_cost: 87.50,
      default_asset_state: Cmdb::CmdbHelper::IN_STOCK,
      default_acquisition_date: Time.zone.now,
      default_warranty_expiry_date: Time.zone.now + 1.year,
      default_serial_number: 'DH21239TAT126'
    },
    level_1_fields: {}
  )
end

def self.build_mouse_config_item
  build_config_item(
    name: 'Logitech Mouse',
    ci_type: 'Consumable',
    impact: Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low],
    end_of_life: Time.zone.today + 4.years,
    level_0_fields: {
      default_product: 'Logitech M705 Wireless Mouse',
      default_vendor: 'Logitech',
      default_asset_state: Cmdb::CmdbHelper::IN_STOCK,
      default_quantity: 50
    },
    level_1_fields: {}
  )
end

def self.build_config_item(name:, ci_type:, set_user: false, impact:, end_of_life:, level_0_fields:, level_1_fields:)
  {
    name: name,
    ci_type: ci_type,
    set_user: set_user,
    impact: impact,
    end_of_life: end_of_life,
    level_0_fields: level_0_fields,
    level_1_fields: level_1_fields
  }
end

# Seed config_item only if ci_type_id is present
Cmdb::ConfigItem.seed_many(:account_id, :name,
                           ci_data.select { |ci| ci_types_mapper[ci[:ci_type]] }.map do |ci|
                             {
                               account_id: account.id,
                               user_id: ci[:set_user] ? current_user&.id : nil,
                               ci_type_id: ci_types_mapper[ci[:ci_type]],
                               name: ci[:name],
                               end_of_life: ci[:end_of_life],
                               impact: ci[:impact],
                               author: current_user,
                               workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
                             }
                           end
)

# Seed level 0 fields
Cmdb::CiLevel_0Field.seed_many(:account_id, :config_item_id,
                               ci_data.select { |ci| ci_types_mapper[ci[:ci_type]] }.map do |ci|
                                 config_item = Cmdb::ConfigItem.find_by(name: ci[:name], account_id: account.id)
                                 next unless config_item

                                 level0_data = { config_item_id: config_item.id, account_id: account.id }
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
                               end.compact
)

# Seed level 1 fields
Cmdb::CiLevel_1Field.seed_many(:account_id, :config_item_id,
                               ci_data.select { |ci| ci_types_mapper[ci[:ci_type]] }.map do |ci|
                                 config_item = Cmdb::ConfigItem.find_by(name: ci[:name], account_id: account.id)
                                 next unless config_item

                                 level1_data = { config_item_id: config_item.id, account_id: account.id }
                                 config_item.ci_type.path[1]&.ci_type_fields&.each do |field|
                                   level1_data[field.column_name.to_sym] = ci[:level_1_fields][field.field_type.to_sym]
                                 end
                                 level1_data
                               end.compact
)
