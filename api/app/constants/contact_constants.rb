module ContactConstants
  ARRAY_FIELDS = ['secondary_emails']
  HASH_FIELDS = ['custom_fields']
  COMPLEX_FIELDS = ARRAY_FIELDS | HASH_FIELDS
  CONTACT_FIELDS = %w(active address can_see_all_tickets_from_associated_departments background_information
                      primary_email job_title language mobile_phone_number first_name last_name
                      secondary_emails work_phone_number time_zone time_format department_ids reporting_manager_id location_id external_id vip_user department_names location_name can_see_all_changes_from_associated_departments
                      can_see_all_tickets_from_associated_workspaces can_see_all_tickets_from_associated_workspace_ids).freeze | ARRAY_FIELDS | HASH_FIELDS

  CLEAN_PARAMS_MAPPING = { can_see_all_tickets_from_associated_departments: :department_head, work_phone_number: :phone, mobile_phone_number: :mobile,
                           primary_email: :email, background_information: :description, can_see_all_changes_from_associated_departments: :change_department_head,
                           can_see_all_tickets_from_associated_workspaces: :ticket_workspace_head, can_see_all_tickets_from_associated_workspace_ids: :ticket_workspace_head_ids }.freeze
  STATES = %w( verified unverified deleted blocked vip_user all ).freeze
  TEMPORARY_BLOCKED_AT = Time.parse('2400-01-01 00:00:00 UTC')
  PERMANENT_BLOCKED_AT = Time.parse('2200-01-01 00:00:00 UTC')

  FITLERS = %w( has_logged_in active ).freeze

  VALIDATABLE_DELEGATOR_ATTRIBUTES = %w( custom_field ).freeze

  # TODO: workspace_id query param should be removed from below list after FE fully moved to belongs_to_workspace_id
  INDEX_FIELDS = %w(email phone mobile state has_logged_in active query include_agents workspace_id belongs_to_workspace_id external_id).freeze
  ORDER_BY_MAPPINGS = {
    'NAME' => 'name',
    'EMAIL' => 'email',
    'PHONE' => 'phone',
    'LOCATION_NAME' => 'cmdb_locations.name'
  }.freeze
  DEFAULT_ORDER_BY = :name
  DEFAULT_ORDER_TYPE = :asc

  ALLOWED_SUB_STRING_SEARCH = { first_name: 'first_name', last_name: 'last_name', name: 'name', primary_email: 'primary_email', work_phone_number: 'phone', mobile_phone_number: 'mobile'}

  ALLOWED_INCLUDE_PARAMS = %w( user_field_groups )

  FILTER_MAPPING = { "has_logged_in" => { "true" => 'has_logged_in', "false" => 'has_not_logged_in'}, "active" => { "true" => 'all', "false" => 'deleted'}}

  SCOPE_BASED_ON_ACTION = {
    'update'  => { blocked: false, delta: true },
    'destroy' => { deleted: false, blocked: false },
    'convert_to_agent' => { deleted: false, blocked: false },
    'forget' => { delta: true }
  }.freeze

  # Based on limitation specified in Helpdesk::Attachment ( def image? )
  ALLOWED_AVATAR_SIZE = 5 * 1024 * 1024

  MAILER_DAEMON_REGEX = /MAILER-DAEMON@(.+)/i.freeze

  # Only xxx.jpg and xxx.png are allowed to upload
  AVATAR_EXT = %w( .jpg .jpeg .jpe .png ).freeze
  AVATAR_CONTENT = { '.jpg' => 'image/jpeg', '.jpeg' => 'image/jpeg', '.jpe' => 'image/jpeg', '.png' => 'image/png' }.freeze

  TIMEZONES = ActiveSupport::TimeZone.all.map(&:name).freeze

  LANGUAGES = I18n.available_locales.map(&:to_s).freeze
  TIER_1_LANGUAGES = %w[de fr es pt-BR nl sv-SE es-LA en].freeze

  # Max other email count excluding the primary email
  MAX_OTHER_EMAILS_COUNT = (User::MAX_USER_EMAILS - 1)

  # Routes that doesn't accept any params
  NO_PARAM_ROUTES = %w(restore).freeze

  ATTRIBUTES_TO_BE_STRIPPED = %w(address email job_title language first_name last_name mobile phone time_zone time_format custom_fields secondary_emails).freeze

  # Wrap parameters args
  WRAP_PARAMS = [:api_contact, exclude: [], format: [:json, :multipart_form]].freeze

  # This for Journey Guest User
  DEFAULT_PHONE_NUMBER = %q(0000000000)

  ALLOWED_CONTENT_TYPE_FOR_ACTION = {
    create: [:json, :multipart_form],
    update: [:json, :multipart_form],
    convert_to_agent: [:json]
  }.freeze

  FIELD_MAPPINGS = {
    "primary_email.email": :primary_email, base: :primary_email, phone: :work_phone_number, mobile: :mobile_phone_number, description: :background_information, email: :primary_email, custom_field: :custom_fields, department_head: :can_see_all_tickets_from_associated_departments, change_department_head: :can_see_all_changes_from_associated_departments, ticket_workspace_head: :can_see_all_tickets_from_associated_workspaces
  }.freeze

  LOAD_OBJECT_EXCEPT = [:get_ids, :delete_multiple, :get_tab_count, :es_search, :unblock_multiple, :invite_multiple, :restore_multiple, :configure_export, :export].freeze

  FRESHID_USER_ATTRIBUTES = [:first_name, :middle_name, :last_name, :phone, :mobile, :job_title, :time_zone, :language].freeze

  REQUESTER_PRIVILEGES = [:department_head, :change_department_head, :ticket_workspace_head, :view_projects, :work_on_projects, :manage_own_projects, :view_manage_project_task_reports, :manage_project_members_workload].freeze
  def self.freshid_user_attributes_const
    if Account.current.freshid_org_v2_enabled?
      FRESHID_USER_ATTRIBUTES
    else
      (FRESHID_USER_ATTRIBUTES - [:time_zone, :language]).freeze
    end
  end
  # the values of the below keys will be converted to a array even if nil, string etc. ref prepare_array_fields method
  PREPARE_ARRAY_FIELDS = [:department_ids, :department_names, :secondary_emails].freeze

  # Custom field types that require text input sanitization
  TEXT_INPUT_CUSTOM_FIELD_TYPES = [:custom_text, :custom_paragraph, :custom_phone_number].freeze
end.freeze
