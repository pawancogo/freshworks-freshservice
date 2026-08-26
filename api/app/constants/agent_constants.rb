# frozen_string_literal: true

module AgentConstants
  STATES = %w( occasional fulltime ).freeze
  FITLERS = %w( has_logged_in active).freeze
  FILTER_MAPPING = { 
    "has_logged_in" => { "true" => 'has_logged_in', "false" => 'has_not_logged_in'},
    "active" => { "true" => 'active', "false" => 'deactive'}
  }.freeze
  INDEX_FIELDS = %w( state email phone mobile has_logged_in active query location_name department_name type search_term workspace_id include_skill_count external_id).freeze
  ARRAY_FIELDS = %w( roles member_of observer_of workload_configs).freeze
  FIELDS = %w(first_name last_name email work_phone_number mobile_phone_number department_ids can_see_all_tickets_from_associated_departments time_zone time_format job_title language signature occasional scoreboard_level_id reporting_manager_id address location_id background_information external_id vip_user department_names location_name license_type belongs_to_workspace_ids api_key_enabled).freeze | ARRAY_FIELDS
  WORKSCHEDULE_FIELD = %w(work_schedule_id).freeze
  TICKET_SCOPES = Helpdesk::Roles::PERMISSION_TOKENS_BY_KEY.keys
  USER_DEFAULT_FIELDS = %w(first_name last_name email phone mobile time_zone time_format job_title language role_ids roles department_head reporting_manager_id address location_id description external_id vip_user api_key_enabled belongs_to_workspace_ids workload_configs work_schedule_id).freeze
  USER_FIELDS = %w(custom_fields).freeze | USER_DEFAULT_FIELDS
  VALIDATABLE_DELEGATOR_ATTRIBUTES = %w( custom_field ).freeze
  CLEAN_PARAMS_MAPPING = { can_see_all_tickets_from_associated_departments: :department_head, signature: :signature_html, work_phone_number: :phone, mobile_phone_number: :mobile, background_information: :description}
  FIELD_MAPPINGS = { "primary_email.email": :email, "base": :email, "user.multiple": :multiple, phone: :work_phone_number, mobile: :mobile_phone_number, signature_html: :signature, department_head: :can_see_all_tickets_from_associated_departments, description: :background_information}.freeze
  ALLOWED_SUB_STRING_SEARCH = { first_name: 'first_name', last_name: 'last_name', name: 'name', email: 'primary_email', work_phone_number: 'phone', mobile_phone_number: 'mobile'}

  AGENT_FIELDS_FOR_ALL = { name: { label: 'Full Name', dom_type: :text, field_type: Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:text] },
                                  email: { label: 'Email', dom_type: :email, field_type: Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:email] },
                                  job_tile: { label: 'Title', dom_type: :text, field_type: Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:text] },
                                  work_phone: { label: 'Work Phone', dom_type: :phone_number, field_type: Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:phone_number] },
                                  mobile_phone: { label: 'Mobile Phone', dom_type: :phone_number, field_type: Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:phone_number] },
                                  location:{ label: 'Location', dom_type: :dropdown, field_type: Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:dropdown]},
                                  department_ids: { label: 'Department', dom_type: :text, field_type: Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:text] },
                                  reporting_manager: { label: 'Reporting Manager', dom_type: :text, field_type: Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:text] },
                                  address: { label: 'Address', dom_type: :paragraph, field_type: Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:paragraph] },
                                  groups: { label:'Groups', dom_type: :dropdown, field_type: Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:dropdown] },
                                  role: { label: 'Roles', dom_type: :dropdown, field_type: Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:dropdown] },
                                  description: { label: 'Background Information', dom_type: :paragraph, field_type: Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:paragraph] }
                                }.freeze
  AGENT_TIME_ZONE = { time_zone: { label: 'Time Zone', dom_type: :dropdown, field_type: Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:dropdown]} }.freeze
  AGENT_TIME_FORMAT = { time_format: { label: 'Time Format', dom_type: :dropdown, field_type: Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:dropdown]} }.freeze
  AGENT_LANGUAGE = { language: { label: 'Language', dom_type: :dropdown, field_type: Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:dropdown]} }.freeze
  AGENT_GAMIFICATION = { level: { label: 'Label', dom_type: :dropdown, field_type: Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:dropdown] } }.freeze

  AGENT_MANDATORY_FIELDS = [:name, :email, :occasional, :roles].freeze
  MAP_ROLE_FIELDS = [:roles, :workspace_id].freeze
  MAP_GROUP_FIELDS = [:member_of, :observer_of, :workspace_id].freeze
  CREATE_OR_UPDATE_AGENT_FIELDS = [:member_of, :observer_of, :roles, :workspace_id, :promote_as_managers].freeze
  DEFAULT_WORKSPACE_MANAGER_SCOPE = User::TOKEN_MAPPING_BY_SCOPE[0].freeze
  AGENT_DEPARTMENT_UPDATE_MANDATORY_FIELDS = [:department_users_attributes, :department_head].freeze
  WORKSPACE_FIELD = [:workspace_ids].freeze
  DEFAULT_SEARCHABLE_FIELDS = [:name, :email].freeze
  BUSINESS_AGENT_ALLOWED_IRIS_NOTIFS = [ :service_request_approval, :service_request_decision, :ticket_created,
    :customer_response_created, :private_note_created, :public_note_created, :ticket_assigned_to_group, :ticket_assigned, :ticket_status_updated, :article_request,
    :article_request_decision, :knowledge_cue_refreshed ]
  DEPRECATED_FIELDS = %w(role_ids group_ids).freeze
  PER_PAGE_COUNT_FIELD = %w(per_page_count).freeze
  THEME_PREFERENCES = %w(system light dark)
  ALLOWED_INCLUDE_PARAMS = %w( user_field_groups )
  BULK_UPDATE_PARAMS = %w( ids work_schedule_id workload_configs )
  BULK_UPDATE_LIMIT = 30
  LOAD_LIMIT_MAX_VALUE = 999
end.freeze
