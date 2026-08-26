# frozen_string_literal: true
TRANSFORM_SUPPORTED_FIELDS = %i(contact_name phone mobile email city state country zip)

def mock_vendor_hypertail_response_create
  {
    data: { content: { type: 'itil_vendor', properties: { actor: { name: 'vinoth' }, id: 18, created_at: '2024-12-15T16:57:44+05:30', updated_at: '2024-12-15T16:57:44+05:30', name: 'Wolksvagen', vendor_type: 0, contact_name: 'Christofer', phone: '8982113', mobile: '9876123452', email: 'chris@yopmail.com', city: 'Chennai', state: 'Tamil Nadu', country: 'India', zip: '600096', workspace_filter: 1, description: 'dsdewfse', custom_fields: [{ name: 'cf_acheck', column: 'cf_boolean01', label: 'acheck', value: true, type: 'checkbox' }, { name: 'cf_atext', column: 'cf_blob01', label: 'atext', value: 'high variants', type: 'text' }, { name: 'cf_anumber', column: 'cf_bigint01', label: 'anumber', value: 123, type: 'big_number' }, { name: 'cf_adrop', column: 'cf_number01', label: 'adrop', value: 'Sec choice', type: 'dropdown' }], address: 'sdsfddef', ip_address: '127.0.0.1' }, changes: { name: [nil, 'Wolksvagen'], description: [nil, 'dsdewfse'], account_id: [nil, 7234927], contact_name: [nil, 'Christofer'], email: [nil, 'chris@yopmail.com'], phone: [nil, '8982113'], mobile: [nil, '9876123452'], address: [nil, 'sdsfddef'], country: [nil, 'India'], state: [nil, 'Tamil Nadu'], city: [nil, 'Chennai'], zip: [nil, '600096'], id: [nil, 18], created_at: [nil, '2024-12-15T16:57:44+05:30'], updated_at: [nil, '2024-12-15T16:57:44+05:30'], api_name: [nil, 'wolksvagen'], created_by: [nil, 11], updated_by: [nil, 11], custom_fields: { cf_anumber: [nil, 123], cf_adrop: ['', 'Sec choice'], cf_acheck: [false, true], cf_atext: [nil, 'high variants'] }}, system_changes: [ ] }, object: { type: 'itil_vendor' }, account_id: '7234927', action: 'create', timestamp: 1.734069620711E12, actor: { id: '11', name: 'vinoth', type: '0' }}
  }
end

def mock_vendor_hypertail_response_update
  {
    data: { content: { type: 'itil_vendor', properties: { actor: { name: 'vinoth' }, id: 18, created_at: '2024-12-15T16:57:44+05:30', updated_at: '2024-12-15T17:02:59+05:30', name: 'Wolksvagen updated', vendor_type: 0, contact_name: 'Christofer v', phone: '', mobile: '', email: '', city: 'Chennai', state: 'Tamil Nadu', country: 'India', zip: '600096', workspace_filter: 1, description: '', custom_fields: [{ name: 'cf_acheck', column: 'cf_boolean01', label: 'acheck', value: false, type: 'checkbox' }, { name: 'cf_atext', column: 'cf_blob01', label: 'atext', value: 'updated text', type: 'text' }, { name: 'cf_anumber', column: 'cf_bigint01', label: 'anumber', value: nil, type: 'big_number' }, { name: 'cf_adrop', column: 'cf_number01', label: 'adrop', value: 'First Choice', type: 'dropdown' }], address: 'sdsfddef', ip_address: '127.0.0.1' }, changes: { name: ['Wolksvagen', 'Wolksvagen updated'], description: ['dsdewfse', ''], contact_name: ['Christofer', 'Christofer v'], email: ['chris@yopmail.com', ''], phone: ['8982113', ''], mobile: ['9876123452', ''], updated_at: ['2024-12-15T16:57:44+05:30', '2024-12-15T17:02:59+05:30'], custom_fields: { cf_anumber: [123, nil], cf_adrop: ['Sec choice', 'First Choice'], cf_acheck: [true, false], cf_atext: ['high variants', 'updated text'] }}, system_changes: [ ] }, object: { type: 'itil_vendor' }, account_id: '7234927', action: 'update', timestamp: 1.734069620711E12, actor: { id: '11', name: 'vinoth', type: '0' }}
  }
end

def mock_vendor_hypertail_response_destroy
  {
    data: { content: { type: 'itil_vendor', properties: { actor: { name: 'vinoth' }, id: 17, created_at: '2024-12-13T11:30:20+05:30', updated_at: '2024-12-13T12:03:17+05:30', name: 'Lenovo', vendor_type: 0, contact_name: 'vinoth', phone: '128734', mobile: '879635421', email: 'vinoth.christofer@freshworks.com', city: 'Dubai', state: nil, country: 'UAE', zip: '683512', workspace_filter: 1, ip_address: '127.0.0.1' }, changes: { }, system_changes: [ ]}, object: { type: 'itil_vendor' }, account_id: '6957493', action: 'destroy', timestamp: 1.733340519001E12, actor: { id: '6', name: 'vinoth', type: '0' }}
  }
end

def mock_vendor_hypertrail_single_update_response(field, values)
  payload = { data: { content: { type: 'itil_vendor', properties: { actor: { name: 'vinoth' }, id: 18, created_at: '2024-12-15T16:57:44+05:30', updated_at: '2024-12-15T17:02:59+05:30', name: 'Wolksvagen updated', vendor_type: 0, contact_name: 'Christofer v', phone: '', mobile: '', email: '', city: 'Chennai', state: 'Tamil Nadu', country: 'India', zip: '600096', workspace_filter: 1, description: '', custom_fields: [{ name: 'cf_acheck', column: 'cf_boolean01', label: 'acheck', value: false, type: 'checkbox' }, { name: 'cf_atext', column: 'cf_blob01', label: 'atext', value: 'updated text', type: 'text' }, { name: 'cf_anumber', column: 'cf_bigint01', label: 'anumber', value: nil, type: 'big_number' }, { name: 'cf_adrop', column: 'cf_number01', label: 'adrop', value: 'First Choice', type: 'dropdown' }], address: 'sdsfddef', ip_address: '127.0.0.1' }, changes: {}, system_changes: [] }, object: { type: 'itil_vendor' }, account_id: '7234927', action: 'update', timestamp: 1.734069620711E12, actor: { id: '11', name: 'vinoth', type: '0' }}}
  if field == :custom_fields
    payload[:data][:content][:changes][:custom_fields] = values
  else
    payload[:data][:content][:changes][field] = [values[0], values[1]]
  end
  payload
end

def expected_output_vendor_create(module_name, hypertrail_response)
  properties = hypertrail_response[:data][:content][:properties]
  resp = []
  resp << [I18n.t('audit_log.jolt_common.description.creation', module_name: module_name, name: properties[:name])]
  resp << [I18n.t('audit_log.jolt_common.label.set_large_fields', attribute_name:  I18n.t('audit_log.jolt_common.label.description'))] if properties[:description].present?
  add_address_field_create(properties, resp)
  add_transform_text_fields_create(properties, resp)
  add_custom_fields_create(hypertrail_response[:data][:content][:changes], resp) if hypertrail_response.dig(:data, :content, :changes, :custom_fields).present?
  resp
end

def add_address_field_create(properties, resp)
  return if properties[:address].blank?
  resp << [I18n.t('audit_log.jolt_common.label.set_large_fields', attribute_name:  I18n.t('audit_log.jolt_common.label.itil_vendor.address'))]
end

def add_transform_text_fields_create(properties, resp)
  TRANSFORM_SUPPORTED_FIELDS.each do |field|
    resp << [I18n.t('audit_log.jolt_common.description.set_attribute', attribute_name: I18n.t("audit_log.jolt_common.label.itil_vendor.#{field.to_s}"), attribute_val: properties[field])] if properties[field].present?
  end
end

def expected_output_vendor_update(module_name, hypertrail_response)
  changes = hypertrail_response[:data][:content][:changes]
  resp = []
  resp << [I18n.t('audit_log.jolt_common.description.updation', module_name: module_name, name: hypertrail_response[:data][:content][:properties][:name])] unless single_line_update?(changes)
  add_name_update(changes, resp)
  add_supported_fields_update(changes, resp)
  add_large_fields_update(changes, resp)
  add_custom_fields_update(changes, resp)
  resp
end

def add_name_update(changes, resp)
  return if changes[:name].blank?
  resp << [I18n.t('audit_log.jolt_common.description.update', field: I18n.t('audit_log.jolt_common.label.name'), previous_val: changes[:name][0], new_val: changes[:name][1])]
end

def add_large_fields_update(changes, resp)
  %i(description address).each do |field|
    resp << Array.wrap(I18n.t('audit_log.jolt_common.label.itil_vendor.modify_large_fields', attribute_name: I18n.t("audit_log.jolt_common.label.itil_vendor.#{field.to_s}"))) if changes[field].present?
  end
end

def add_supported_fields_update(changes, resp)
  changes.keys.each do |field|
    next if changes[field].blank? || !TRANSFORM_SUPPORTED_FIELDS.include?(field)
    previous_val = changes[field][0].nil? ? 'None' : changes[field][0]
    new_val = changes[field][1].nil? ? 'None' : changes[field][1]
    resp << Array.wrap( I18n.t('audit_log.jolt_common.description.update', field: I18n.t("audit_log.jolt_common.label.itil_vendor.#{field.to_s}"), previous_val: previous_val, new_val: new_val) )
  end
end

def add_custom_fields_update(changes, resp)
  changes[:custom_fields]&.sort.to_h.each do |c_field|
    field_name = c_field[0]
    values = c_field[1]
    old_value = parse_value(values[0], field_name)
    new_value = parse_value(values[1], field_name)
    field_label = active_vendor_fields.dig(field_name.to_s, :label) || field_name.to_s.split('_')[1..-1].map(&:capitalize).join(' ')
    resp << Array.wrap(I18n.t('audit_log.jolt_common.description.update', field: field_label, previous_val: old_value, new_val: new_value))
  end
end

def parse_value(value = nil, field_name = nil)
  return 'None' if value.nil? || (value.respond_to?(:empty?) && value.empty?)
  return Time.zone.parse(value).strftime(::Account.current.date_type(:short_day_separated)) if active_vendor_fields.dig(field_name.to_s, :field_type) == :custom_date
  value
end

def add_custom_fields_create(changes, resp)
  custom_fields = changes.dig(:custom_fields)&.sort.to_h
  custom_fields.each do |c_field|
    field_name = c_field[0]
    value = parse_value(c_field[1][1], field_name)
    field_label = active_vendor_fields.dig(field_name.to_s, :label) || field_name.to_s.split('_')[1..-1].map(&:capitalize).join(' ')
    resp << Array.wrap( I18n.t('audit_log.jolt_common.description.set_attribute', attribute_name: field_label, attribute_val: value) )
  end
end

def active_vendor_fields
  @active_fields ||= {}.tap do |hsh|
    Account.current.vendor_form.active_fields.each do |vendor_field|
      hsh[vendor_field.name] = { label: vendor_field.label, field_type: vendor_field.field_type }
    end
  end
end

def parse_date(date_str)
  return if date_str.nil?
  date_str.split('T').first
end

def single_line_update?(changes)
  changed_keys = (changes.keys.map(&:to_s) - ::AuditLog::Transformers::TransformerConstants::CHANGE_IGNORE_KEYS.to_a)
  return false if changed_keys.size > 1
  return single_custom_field_update?(changes) if changed_keys.size == 0 && changes[:custom_fields].present?
  true
end

def single_custom_field_update?(changes)
  changes[:custom_fields].keys.size == 1
end
