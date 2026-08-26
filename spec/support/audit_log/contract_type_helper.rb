# frozen_string_literal: true
def mock_contract_type_hypertail_response_create(options = {})
  {
    data: {
      actor: { name: 'System' },  timestamp: 1.732543450979E12,  object: { type: 'cmdb_contracttype' },  account_id: '99887766563',  content: { associations: {},  system_changes: [],  changes: { name: [ nil, 'Monthly lease' ], description: [ nil, 'alternate lease for monthly contracts' ], account_id: [ nil, 99887766563 ], id: [ nil, 5 ], created_at: [ nil, '2024-11-25T19:34:10+05:30' ], updated_at: [ nil, '2024-11-25T19:34:10+05:30' ] }, properties: { actor: { name: 'System' }, name: 'Monthly lease', contract_type_id: 101, workspace_filter: 1, id: 'dc1e8e34-5579-4dc2-a0f1-276e3db63b4e', approval_required: options[:approval_required], description: 'month wise lease contract', ip_address: nil, created_at: '2024-07-25 08:06:49', updated_at: '2024-07-25 08:06:49', }, type: 'cmdb_contracttype' }, action: 'create'
    }
  }
end

def mock_contract_type_hypertail_response_update(options = {})
  result = { data: { content: { type: 'cmdb_contracttype', properties: { actor: { name: 'vinoth' }, id: 9, created_at: '2024-12-05T00:48:57+05:30', updated_at: '2024-12-05T00:57:14+05:30', name: 'Monthly lease contract', contract_type_id: 101, workspace_filter: 1, description: 'Contract to track monthly lease', ip_address: '127.0.0.1'}, changes: {name: [ 'Monthly lease',  'Monthly lease contract' ], description: [ 'Month wise lease contract',  'Contract to track monthly lease' ], updated_at: [ '2024-12-05T00:48:57+05:30',  '2024-12-05T00:57:14+05:30' ]}, system_changes: [ ]}, object: { type: 'cmdb_contracttype' }, account_id: '6957493', action: 'update', timestamp: 1.733340434039E12, actor: { id: '6', name: 'vinoth', type: '0' }} }
  return result if options.blank?
  result[:data][:content][:properties][:approval_required] = options[:approval_required]
  result[:data][:content][:changes][:approval_required] = [!options[:approval_required], options[:approval_required]]
  result
end

def mock_contract_type_hypertail_response_destroy
  {
    data: { content: { type: 'cmdb_contracttype', properties: { actor: { name: 'vinoth' }, id: 9, created_at: '2024-12-05T00:48:57+05:30', updated_at: '2024-12-05T00:57:14+05:30', name: 'Monthly lease contract', contract_type_id: 101, workspace_filter: 1, approval_required: false, ip_address: '127.0.0.1' }, changes: { }, system_changes: [ ]}, object: { type: 'cmdb_contracttype' }, account_id: '6957493', action: 'destroy', timestamp: 1.733340519001E12, actor: { id: '6', name: 'vinoth', type: '0' }}
  }
end

def expected_create_response(module_name, hypertrail_response)
  resp = []
  resp << [I18n.t('audit_log.jolt_common.description.creation', module_name: module_name, name: hypertrail_response[:data][:content][:properties][:name])]
  resp << [I18n.t('audit_log.jolt_common.label.set_large_fields', attribute_name:  I18n.t('audit_log.jolt_common.label.description'))] if hypertrail_response[:data][:content][:properties][:description].present?
  resp
end

def expected_updated_response(module_name, hypertrail_response)
  resp = []
  resp << [I18n.t('audit_log.jolt_common.description.updation',  module_name: module_name, name: hypertrail_response[:data][:content][:properties][:name] )]
  add_name_update(hypertrail_response, resp)
  add_description_update(hypertrail_response, resp)
  resp
end

def add_name_update(hypertrail_response, resp)
  return if hypertrail_response[:data][:content][:changes][:name].blank?
  resp << [I18n.t('audit_log.jolt_common.description.update',  field: I18n.t('audit_log.jolt_common.label.name'), previous_val: hypertrail_response[:data][:content][:changes][:name][0], new_val: hypertrail_response[:data][:content][:changes][:name][1] )]
end

def add_description_update(hypertrail_response, resp)
  return if hypertrail_response[:data][:content][:changes][:description].blank?
  resp << [I18n.t('audit_log.jolt_common.label.cmdb_contracttype.modify_large_fields',  attribute_name: I18n.t('audit_log.jolt_common.label.description') )]
end
