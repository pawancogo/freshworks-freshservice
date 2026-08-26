# frozen_string_literal: true

module Export::CustomReports::Constants::Asset
  RESOURCE = 'cmdb_config_item'

  RESOURCE_MAPPING = {
    name: { label: 'asset_name', resource: RESOURCE },
    ci_type_id: { label: 'CI Type', resource: RESOURCE },
    root_ci_type_id: { label: 'Root CI Type', resource: RESOURCE },
    impact: { label: 'impact', resource: RESOURCE },
    user_id: {label: 'Name', resource: 'helpdesk_user', association_label: 'Used By'},
    location_id: {label: 'Location', resource: RESOURCE},
    agent_id: {label: 'Name', resource: 'helpdesk_user', association_label: 'Managed By'},
    author_type: {label: 'Created By', resource: RESOURCE},
    associated_incidents_count: { label: 'Associated Incidents Count', resource: RESOURCE},
    associated_problems_count: { label: 'Associated Problems Count', resource: RESOURCE},
    associated_changes_count:{ label: 'Associated Changes Count', resource: RESOURCE},
    product_id:{ label: 'Product', resource: RESOURCE},
    vendor_id:{ label: 'Vendor', resource: RESOURCE},
    cost:{ label: 'Cost', resource: RESOURCE},
    product_acq_mode:{ label: 'Mode of Procurement', resource: RESOURCE},
    department_id: { label: 'Name', resource: 'helpdesk_department', association_label: 'Department'}
  }

  RESOURCE_MAPPING_BY_LABEL = RESOURCE_MAPPING.map { |_k, v| [v[:label], resource:v[:resource]] }.to_h

  TABLE_NAME_TO_LEVEL = {
    'cmdb_ci_level_0_fields' => 0,
    'cmdb_ci_level_1_fields' => 1,
    'cmdb_ci_level_2_fields' => 2,
    'cmdb_ci_level_3_fields' => 3,
    'cmdb_ci_level_4_fields' => 4
  }

  CMDB_DEFAULT_FIELDS = %w(asset_tag impact department_id name updated_at created_at display_id roots_ref_id author_type assigned_on)
end
