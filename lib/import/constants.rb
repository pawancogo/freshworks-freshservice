module Import::Constants
  SNOW_API_VERSION = "/api/now/v1"
  ZD_API_VERSION = "api/v2"
  ZEN_API_VERSION = "api/v2"
  FS_API_VERSION = "api/v2"
  PCR = %W(problem change release).freeze
  ATTACHMENT_FIELDS = [:attachments_url, :attachment_username, :attachment_password, :file_names]
  TICKET_FIELDS_IN_CSV_IMPORT = ATTACHMENT_FIELDS + [:asset_name, :assigned_at, :closed_at, :created_at, :department_name, :description, :due_by, :first_assigned_at, :group_name,
                :parent_ticket, :pending_since, :priority, :requester_email, :resolved_at, :responder_email, :status, :subject, :tags, :ticket_id, :ticket_type, :updated_at]
  NOTE_FIELDS_IN_CSV_IMPORT = [:note_id, :ticket_id, :note_created_by, :private, :created_at, :body] + ATTACHMENT_FIELDS
  PROBLEM_FIELDS_IN_CSV_IMPORT = [:problem_id, :requester_email, :responder_email, :subject, :status, :priority, :department_name, :impact, :due_by, :group_name, :description,
                   :created_at, :assigned_at, :closed_at, :known_error, :problem_cause, :problem_impact, :problem_symptom]
  CHANGE_FIELDS_IN_CSV_IMPORT = [:change_id, :requester_email, :responder_email, :subject, :status, :priority, :department_name, :impact, :risk, :type, :group_name, :description,
                  :planned_start_date, :planned_end_date, :created_at, :assigned_at, :closed_at, :change_plan, :change_reason, :change_impact, :backout_plan]
  RELEASE_FIELDS_IN_CSV_IMPORT = [:release_id, :requester_email, :responder_email, :subject, :status, :priority, :department_name, :release_type, :group_name, :description, :planned_start_date, :planned_end_date,
                :work_start_date, :work_end_date, :created_at, :assigned_at, :onhold_at, :inprogress_at, :incomplete_at, :completed_at, :build_plan, :test_plan]
  AGENT_GROUP_FIELDS_IN_CSV_IMPORT = [:name, :email, :job_title, :phone, :mobile, :group_name]
  SOLUTION_FIELDS_IN_CSV_IMPORT = ATTACHMENT_FIELDS + [:category_created_at, :category_description, :category_name, :category_updated_at, :folder_created_at, :folder_updated_at, :folder_description, :folder_name, :folder_visibility, :article_id, :article_created_at, :article_updated_at, :article_description, :article_status, :article_type, :article_title, :article_creator_email]
  IMPORT_SET = 'IMPORT_SET'
  MAX_IMPORT_LIMIT = 5
  IMPORT_TICKET_STATUS_HASH = "IMPORT_TICKET_STATUS_HASH:%{account_id}"
  SERVICENOW_IMPORT_MODELS = [:ticket, :problem, :change, :release]
  TICKET_FIELDS_IN_SNOW_IMPORT = [:ticket_id, :description, :requester_id, :responder_id, :status, :source, :priority, :due_by, :frDueBy, :subject, :group_id,
                   :created_at, :updated_at, :assigned_at, :first_assigned_at, :resolved_at, :closed_at, :pending_since, :urgency, :impact]
  TICKET_MAPPING_FIELDS_IN_SNOW_IMPORT = [:status, :source, :priority, :urgency, :impact]
  TICKET_REQUIRED_FIELDS = [:ticket_id, :description, :requester_id, :subject, :created_at]
  CHANGE_FIELDS_IN_SNOW_IMPORT = [:change_id, :requester_id, :responder_id, :subject, :status, :priority, :impact, :risk, :type, :group_id, :description,
    :planned_start_date, :planned_end_date, :created_at, :assigned_at, :closed_at, :change_plan, :change_reason, :change_impact, :backout_plan]
  CHANGE_MAPPING_FIELDS_IN_SNOW_IMPORT = [:status, :type, :risk, :priority]
  CHANGE_REQUIRED_FIELDS = [:change_id, :requester_id, :subject, :type, :status, :priority, :impact, :risk, :description, :planned_start_date, :planned_end_date]
  RELEASE_FIELDS_IN_SNOW_IMPORT = [:release_id, :requester_id, :responder_id, :subject, :status, :priority, :group_id, :description, :planned_start_date, :planned_end_date,
                    :created_at, :assigned_at, :work_start_date, :work_end_date, :build_plan, :test_plan]
  RELEASE_MAPPING_FIELDS_IN_SNOW_IMPORT = [:status, :priority]
  RELEASE_REQUIRED_FIELDS = [:release_id, :requester_id, :subject, :status, :priority, :description, :planned_start_date, :planned_end_date]
  PROBLEM_FIELDS_IN_SNOW_IMPORT = [:problem_id, :requester_id, :responder_id, :subject, :status, :priority, :impact, :due_by, :group_id, :description,
                    :created_at, :assigned_at, :closed_at, :known_error, :problem_cause, :problem_impact, :problem_symptom]
  PROBLEM_MAPPING_FIELDS_IN_SNOW_IMPORT = [:status, :impact, :priority]
  PROBLEM_REQUIRED_FIELDS = [:problem_id, :requester_id, :subject, :description, :status, :priority, :impact, :due_by]
  SERVICENOW_MAPPING_FIELD_HASH = { ticket: TICKET_MAPPING_FIELDS_IN_SNOW_IMPORT, problem: PROBLEM_MAPPING_FIELDS_IN_SNOW_IMPORT, change: CHANGE_MAPPING_FIELDS_IN_SNOW_IMPORT , release: RELEASE_MAPPING_FIELDS_IN_SNOW_IMPORT }
  SNOW_API_RECORD_FETCH_LIMIT = 100
  SNOW_API_TICKET_LIMIT = 20
  SAMPLE_SNOW_IMPORT_ITEM_COUNT = 100
  ALLOWED_DUE_DATE_RANGE = 3650
  SNOW_IMPORT_READ_TIME_OUT = 30
  SNOW_IMPORT_OPEN_TIME_OUT = 10
  ALLOWED_FAILED_LOGIN_ATTEMPTS = 10
  VIRUS_ERROR = I18n.t('multifile_attachments.virus_found_warning')
  ACCOUNT_DELTA_ERROR = I18n.t('activerecord.errors.messages.delta_error')
  MAX_IMPORT_FILE_SIZE = 300 # in MB
  IMPORT_QUEUES = %w(import_queue import_attachment).freeze
  MAX_CSV_RECORDS_FOR_VALIDATION = 100
  MAX_TIMEOUT_FOR_ATTACHMENT = 30 # secs
  MEMOIZED_FIELD_MAPPING_EXPIRY = 2592000 # 30 days
  # Below hash contains all the supported field data types of both Freshdesk and Zendesk. Currently MutliSelect
  # Data type is not supported in Freshservice. When we are supporting, we should add it here.
  IMPORTS_SUPPORTED = [:freshservice, :freshdesk, :zendesk, :csv, :servicenow]

  WORKSPACE_FIELD_TO_TRANSLATION_KEY_MAP = {
    'p_c_first_name' => 'imports.workspace_import.fields.p_c_first_name',
    'p_c_last_name' => 'imports.workspace_import.fields.p_c_last_name',
    'p_c_email' => 'imports.workspace_import.fields.p_c_email',
    'p_c_phone' => 'imports.workspace_import.fields.p_c_phone'
  }

  ZD_FS_FIELD_TYPES_MAPPING = {
    'checkbox' => 'checkbox',
    'text' => 'text',
    'tagger' => 'dropdown',
    'integer' => 'number',
    'textarea' => 'paragraph',
    'decimal' => 'decimal',
    'date' => 'date',
    'multiselect' => 'multi_select_dropdown'
  }
  # Min and Max row count defined here for module level imports
  MIN_ROW_COUNT = 2
  MAX_ROW_COUNT_MODULE_MAP = {
    workspace: 1000,
    contact: 3000,
    department: 1000,
    location: 5000,
  }

  def self.import_status_hash
    Redis::RedisKeys.key(:zendesk_import_status, Account.current.id)
  end
end
