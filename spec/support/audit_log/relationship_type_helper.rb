# frozen_string_literal: true
LABELS = %w(downstream_relation upstream_relation)
IMPACT_DIRECTION = %w(downstream_impact upstream_impact)

def mock_rel_type_hypertail_response_create
  {data: {actor: { id: 11, name: 'Vinoth', type: 0 },  timestamp: 1.732543450979E12,  object: { type: 'cmdb_relationshiptype' },  account_id: '99887766563',  content: { associations: {},  system_changes: [],  changes: {forward_relationship: [nil, 'Receives from'], backward_relationship: [nil, 'Gives to'], description: [nil, 'Request flow relationship type'], account_id: [nil, 7234927], additional_info: [nil, '{\'downstream_impact\':true,\'upstream_impact\':false}'], id: [nil, 103], created_at: [nil, '2025-01-07T19:02:46+05:30'], updated_at: [nil, '2025-01-07T19:02:46+05:30'], api_name: [nil, 'receives_from:gives_to'], created_by: [nil, 11], updated_by: [nil, 11]}, properties: { actor: { name: 'Vinoth' }, id: 103, created_at: '2025-01-07T19:02:46+05:30', updated_at: '2025-01-07T19:02:46+05:30', description: 'Request flow relationship type', is_default: false, downstream_relation: 'Receives from', upstream_relation: 'Gives to', downstream_impact: true, upstream_impact: false, workspace_filter: 1 }, type: 'cmdb_relationshiptype' }, action: 'create'}}
end

def mock_rel_type_hypertail_response_update
  {data: {actor: { id: 11, name: 'Vinoth', type: 0 },  timestamp: 1.732543450979E12,  object: { type: 'cmdb_relationshiptype' },  account_id: '99887766563',  content: { associations: {},  system_changes: [],  changes: { forward_relationship: ['Receives from', 'Receives request from'], backward_relationship: ['Gives to', 'Sends request to'], description: ['Request flow relationship type', 'API request flow relationship type'], additional_info: ['{\'downstream_impact\':true,\'upstream_impact\':false}', '{\'downstream_impact\':false,\'upstream_impact\':true}'], updated_at: ['2025-01-07T19:02:46+05:30', '2025-01-07T19:21:47+05:30']}, properties: { actor: { name: 'Vinoth' }, id: 103, created_at: '2025-01-07T19:02:46+05:30', updated_at: '2025-01-07T19:21:47+05:30', description: 'API request flow relationship type', is_default: false, downstream_relation: 'Receives request from', upstream_relation: 'Sends request to', downstream_impact: false, upstream_impact: true, workspace_filter: 1 }, type: 'cmdb_relationshiptype' }, action: 'update'}}
end

def mock_rel_type_hypertrail_response_destroy
  {data: { content: { type: 'cmdb_relationshiptype', properties: { actor: { name: 'Vinoth' }, id: 103, created_at: '2025-01-07T19:02:46+05:30', updated_at: '2025-01-07T19:21:47+05:30', description: 'API request flow relationship type', is_default: false, downstream_relation: 'Receives request from', upstream_relation: 'Sends request to', downstream_impact: false, upstream_impact: true, workspace_filter: 1 }, changes: { }, system_changes: [ ]}, object: { type: 'cmdb_relationshiptype' }, account_id: '6957493', action: 'destroy', timestamp: 1.733340519001E12, actor: { id: '6', name: 'vinoth', type: '0' }}}
end

def expected_rt_create_response(module_name, hypertrail_response)
  resp = []
  resp << [I18n.t('audit_log.jolt_common.description.creation', module_name: module_name, name: hypertrail_response[:data][:content][:properties][:upstream_relation])]
  label_create(resp, hypertrail_response)
  set_description(resp, hypertrail_response)
  impact_direction_set(resp, hypertrail_response)
  resp
end

def expected_rt_update_response(module_name, hypertrail_response)
  resp = []
  changes = hypertrail_response[:data][:content][:changes]
  label_update(resp, changes)
  description_update(resp) if changes[:description].present?
  impact_direction_update(resp, changes[:additional_info]) if changes[:additional_info].present?
  resp.unshift([I18n.t('audit_log.jolt_common.description.updation', module_name: module_name, name: hypertrail_response[:data][:content][:properties][:upstream_relation])]) if resp.size > 1
  resp
end

def label_create(resp, hypertrail_response)
  LABELS.each { |label| resp << Array.wrap(I18n.t('audit_log.jolt_common.description.set_attribute', attribute_name: I18n.t("audit_log.jolt_common.label.cmdb_relationshiptype.#{label}"), attribute_val: hypertrail_response[:data][:content][:properties][label.to_sym])) }
end

def set_description(resp, hypertrail_response)
  return if hypertrail_response[:data][:content][:properties][:description].blank?
  resp << Array.wrap(I18n.t('audit_log.jolt_common.label.set_large_fields', attribute_name:  I18n.t('audit_log.jolt_common.label.description')))
end

def impact_direction_set(resp, hypertrail_response)
  IMPACT_DIRECTION.each { |impact| resp << Array.wrap(I18n.t('audit_log.jolt_common.label.set_large_fields', attribute_name: I18n.t("audit_log.jolt_common.label.cmdb_relationshiptype.#{impact}"))) if hypertrail_response[:data][:content][:properties][impact.to_sym] }
end

def label_update(resp, changes)
  %i(backward_relationship forward_relationship).each do |label|
    next unless changes.key?(label)
    key_name = (label == :backward_relationship) ? 'upstream_relation' : 'downstream_relation'
    resp << Array.wrap( I18n.t('audit_log.jolt_common.description.update', field: I18n.t("audit_log.jolt_common.label.cmdb_relationshiptype.#{key_name}"), previous_val: parse_value(changes[label][0]), new_val: parse_value(changes[label][1])))
  end
end

def description_update(resp)
  resp << Array.wrap(I18n.t('audit_log.jolt_common.label.modify_large_fields', attribute_name:  I18n.t('audit_log.jolt_common.label.description')))
end

def impact_direction_update(resp, add_changes)
  impact_changes = add_changes.map { |val| YAML.safe_load(val) rescue {} }
  IMPACT_DIRECTION.each do |impact_dir|
    next unless impact_changes.last.key?(impact_dir)
    translate_key = impact_changes.last[impact_dir] ? 'audit_log.jolt_common.label.set_large_fields' : 'audit_log.jolt_common.label.cmdb_relationshiptype.remove_impact'
    resp << Array.wrap(I18n.t(translate_key, attribute_name: I18n.t("audit_log.jolt_common.label.cmdb_relationshiptype.#{impact_dir}")))
  end
end

def parse_value(val)
  (val.nil? || val == 'null' || (val.respond_to?(:empty?) && val.empty?)) ? TransformerConstants::NONE : val
end
