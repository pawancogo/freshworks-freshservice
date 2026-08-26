# frozen_string_literal: true
TRANSFORM_SUPPORTED_FIELDS = %i(name manufacturer depreciation_id acq_mode ci_type_id status)
CHANGE_IGNORE_KEYS = Set.new(%w[updated_at updated_by created_by created_at item_type api_name id custom_fields])
UPDATE_IGNORE_KEY = %w(description description_html)
NONE_VALUE = 'None'

def mock_product_hypertail_response_create
  {
    data: {content: {type: 'itil_product', properties: {actor: {name: 'Vino R'}, acq_mode: 1, category_id: 1, ci_type_id: 1, description: 'Apple Product Test', created_at: '2025-01-07T11:17:27+05:30', depreciation_id: 1,  manufacturer: 'Apple', id: 19000249548, name: 'Apple Mac book Pro', status: 1, updated_at: '2025-01-07T11:17:27+05:30', workspace_filter: 1, ip_address: '14.98.113.242'}, changes: {account_id: [nil, 415094], acq_mode: [nil, 1], api_name: [nil, 'apple_mac_book_pro'], category_id: [nil, 19000618664], ci_type_id: [nil, 1], created_at: [nil, '2025-01-07T11:17:27+05:30'], created_by: [nil, 19005465835], depreciation_id: [nil, 19000039809], description: [nil, 'Apple Product Test'], description_html: [nil, '<div>Apple Product Test</div>'], id: [nil, 19000249548], manufacturer: [nil, 'Apple'], name: [nil, 'Apple Mac book Pro'], status: [nil, 1], updated_at: [nil, '2025-01-07T11:17:27+05:30'], updated_by: [nil, 19005465835]}, system_changes: []}, object: {type: 'itil_product'}, account_id: '415094', action: 'create', timestamp: 1736228848003.0, actor: {id: '19005465835', name: 'Vino R', type: '0'}}
   }
end

def mock_product_hypertail_response_update
  {
    data: {content: {type: 'itil_product', properties: {actor: {name: 'Vino R'}, acq_mode: 1, category_id: 1, ci_type_id: 1, description: 'Apple Product Test', created_at: '2025-01-07T11:17:27+05:30', depreciation_id: 1, id: 19000249548, name: 'Apple Mac book Pro Updated', status: 2, updated_at: '2025-01-07T11:17:57+05:30', workspace_filter: 1, ip_address: '115.112.69.51'}, changes: { name: ['Apple Mac book Pro', 'Apple Mac book Pro Updated'], ci_type_id: [2, 1], depreciation_id: [2, 1], acq_mode: [5, 1], manufacturer: ['Apple', 'Apple Updated'],  description: [nil, 'Apple Product Test'], description_html: [nil, '<div>Apple Product Test</div>'] , status: [1, 2], updated_at: ['2025-01-07T11:17:41+05:30', '2025-01-07T11:17:57+05:30']}, system_changes: []}, object: {type: 'itil_product'}, account_id: '415094', action: 'update', timestamp: 1736228877260.0, actor: {id: '19005465835', name: 'Vino R', type: '0'}}
  }
end

def mock_product_hypertail_response_destroy
  {
    data: {content: {type: 'itil_product', properties: {actor: {name: 'Vino R'}, id: 1, created_at: '2025-01-07T11:17:27+05:30', updated_at: '2025-01-07T11:17:57+05:30', name: 'Apple Mac book Pro', ci_type_id: 1, status: 2, acq_mode: 1, depreciation_id: 1, category_id: 1, workspace_filter: 1, ip_address: '115.112.69.51'}, changes: {}, system_changes: []}, object: {type: 'itil_product'}, account_id: '415094', action: 'destroy', timestamp: 1736228887435.0, actor: {id: '19005465835', name: 'Vino R', type: '0'}}
  }
end

def mock_product_hypertrail_single_update_response(field, values)
  payload = {data: {content: {type: 'itil_product', properties: {actor: {name: 'Vino R'}, acq_mode: 1, category_id: 1, ci_type_id: 1, created_at: '2025-01-07T11:17:27+05:30', depreciation_id: 1, id: 19000249548, name: 'Apple Mac book Pro', status: 2, updated_at: '2025-01-07T11:17:57+05:30', workspace_filter: 1, ip_address: '115.112.69.51'}, changes: {}, system_changes: []}, object: {type: 'itil_product'}, account_id: '415094', action: 'update', timestamp: 1736228877260.0, actor: {id: '19005465835', name: 'Vino R', type: '0'}}}
  payload[:data][:content][:changes][field] = [values[0], values[1]]
  payload
end

def expected_output_product_create(module_name, hypertrail_response)
  properties = hypertrail_response[:data][:content][:properties]
  resp = []
  resp << [I18n.t('audit_log.jolt_common.description.creation', module_name: module_name, name: properties[:name])]
  resp << [I18n.t('audit_log.jolt_common.label.set_large_fields', attribute_name:  I18n.t('audit_log.jolt_common.label.description'))] if properties[:description].present?
  add_lookup_field_create(properties, resp)
  resp
end

def expected_output_product_update(module_name, hypertrail_response)
  changes = hypertrail_response[:data][:content][:changes]
  resp = []
  add_description(module_name, hypertrail_response, changes, resp)
  changed_keys = changes.keys.map(&:to_s) - CHANGE_IGNORE_KEYS.to_a - UPDATE_IGNORE_KEY
  changed_keys.each do |field|
    field = field.to_sym
    if changes[field]
      previous_val, new_val = fetch_values(changes, field)
      resp << ["Modified #{translated_field(field)} from <strong>#{previous_val}</strong> to <strong>#{new_val}</strong>"]
    end
  end
  resp
end

def add_description(module_name, hypertrail_response, changes, resp)
  resp << [I18n.t('audit_log.jolt_common.description.updation', module_name: module_name, name: hypertrail_response[:data][:content][:properties][:name])] if changes.size > 1
  resp << [I18n.t('audit_log.jolt_common.label.modify_large_fields', attribute_name:  I18n.t('audit_log.jolt_common.label.description'))] if changes[:description].present?
  resp
end

def add_lookup_field_create(properties, resp)
  TRANSFORM_SUPPORTED_FIELDS.each do |field|
    if properties[field]
      attribute_value = fetch_create_value(properties, field) if properties[field] && field != :name
      resp << ["Set #{translated_field(field)} <strong>#{attribute_value}</strong>"] if field && attribute_value.present?
    end
  end
end

def depreciation_name(value)
  Cmdb::Finance::Depreciation.find_by(id: value)&.name
end

def fetch_values(changes, field)
  transformation_method = transformation_methods[field] || transformation_methods[:default]
  previous_val = transform_value(changes[field][0], transformation_method)
  new_val = transform_value(changes[field][1], transformation_method)
  [previous_val, new_val]
 end

def fetch_create_value(properties, field)
  transformation_method = transformation_methods[field] || transformation_methods[:default]
  transform_value(properties[field], transformation_method)
 end

def transform_value(value, transformation_method)
  (value.nil? || value == 'null' || handle_empty_value(value)) ? NONE_VALUE : transformation_method.call(value)
end

def handle_empty_value(value)
  value.class.eql?(String) ? value.empty? : false
end

def transformation_methods
  {
    depreciation_id: method(:depreciation_name),
    acq_mode: method(:acquisition_mode),
    category_id: method(:asset_type),
    ci_type_id: method(:asset_type),
    status: method(:status),
    default: method(:default_value)
  }
end

def default_value(value)
  value
end

def acquisition_mode(value)
  Itil::Product::MODE_NAMES_BY_KEY[value]
end

def asset_type(value)
  Cmdb::CiType.find_by(id: value)&.label
end

def status(value)
  Itil::Product::STATUS_NAMES_BY_KEY[value]
end

def field_value(value)
  value
end

def translated_field(field)
  (field == :name) ? I18n.t('audit_log.jolt_common.label.name') : I18n.t("audit_log.jolt_common.label.itil_product.#{field}")
end
