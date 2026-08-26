# encoding: utf-8
class User
  module Constants
     extend ActiveSupport::Concern

  USER_ROLES = [
     [ :admin,       "Admin",            1 ],
     [ :poweruser,   "Power User",       2 ],
     [ :customer,    "Customer",         3 ],
     [ :account_admin,"Account admin",   4 ],
     [ :client_manager,"Client Manager", 5 ],
     [ :supervisor,    "Supervisor"    , 6 ]
    ]

  LOAD_OBJECT_EXCEPT = [:map_groups_and_roles_workspace_bulk_update, :create_bulk_agents_in_workspace].freeze

  COMMON_API_OPTIONS = { 
    only: [:id, :name, :email, :created_at, :updated_at, :active, :job_title, :phone, :mobile,
           :description, :time_zone, :deleted, :helpdesk_agent, :external_id,
           :language, :address],
    methods: [:location_name, :time_format, :vip_user]
  }

  USER_API_OPTIONS = {
    only: COMMON_API_OPTIONS[:only], 
    methods: COMMON_API_OPTIONS[:methods] | [:department_names]
  }

  USER_API_OPTIONS_LEGACY_MSP = {
    only: COMMON_API_OPTIONS[:only], 
    methods: COMMON_API_OPTIONS[:methods] | [:company_names]
  }

  USER_API_OPTIONS_MSP = {
    only: USER_API_OPTIONS[:only],
    methods: USER_API_OPTIONS[:methods] | [:belongs_to_workspace_ids]
  }

  CONTACT_API_OPTIONS = { 
    only: COMMON_API_OPTIONS[:only],
    methods: COMMON_API_OPTIONS[:methods] | [:department_names, :custom_field]
  }

  CONTACT_API_OPTIONS_LEGACY_MSP = {
    only: COMMON_API_OPTIONS[:only],
    methods: COMMON_API_OPTIONS[:methods] | [:company_names, :custom_field]
  }

  CONTACT_API_OPTIONS_MSP = {
    only: CONTACT_API_OPTIONS[:only],
    methods: CONTACT_API_OPTIONS[:methods] | [:belongs_to_workspace_ids]
  }

  SCOPE_MAPPING = [
    ["entire_helpdesk", :gl, 0],
    ["member_groups", :all_g, 1],
    ["specified_groups", :spec_g, 2],
    ["assigned_items", :res, 3]
  ]
  SCOPE_MAPPING_BY_TOKEN = Hash[SCOPE_MAPPING.map { |i| [i[0], i[2]] }]

  SCOPE_MAPPING_BY_TOKEN_SYM = SCOPE_MAPPING_BY_TOKEN.symbolize_keys

  TOKEN_MAPPING_BY_SCOPE = SCOPE_MAPPING_BY_TOKEN.invert

  SCOPE_MAPPING_KEY_BY_TOKEN = Hash[SCOPE_MAPPING.map { |i| [i[2], i[1]] }]

  SCOPE_MAPPING_TOKEN_BY_KEY = SCOPE_MAPPING_KEY_BY_TOKEN.invert

  TOKEN_MAPPING_BY_KEY = Hash[SCOPE_MAPPING.map { |i| [i[1], i[0]] }]

  ACCESS_CONTROL_SCOPES = %w(entire_helpdesk member_groups assigned_items).freeze

  ENTIRE_HELPDESK_ROLES = ["Admin", "Account Admin"].freeze # Don't use %w for spaced words

# This code will be uncommented while we add on boarding manual using inline manuals
  # INLINE_MANUAL = {
  #   'admin_topic' => 3649,
  #   'agent_topic' => 6266
  # }

  # For preventing non-agents from updating inaccessible user attibutes
  PROTECTED_ATTRIBUTES = ["email", "password", "password_confirmation", "primary_email_attributes", 
                          "user_emails_attributes", "customer_id", "client_manager", 
                          "helpdesk_agent", "role_ids", "customer_attributes", "company_name"]

  USER_SECONDARY_ATTRIBUTES = ["avatar", "time_zone", "phone", "mobile","address", "external_id", 
    "job_title", "language", "description","reporting_manager_id", "location_id", "ad_user"] #client_manager will be moved directly

  MERGE_VALIDATIONS = [["emails", 5]] #[Attribute, limit] ["phone", 1]

  MAX_USER_EMAILS = 5

  FRESHID_V2_FIELD_MAX_LENGTH = 128

  FRESHID_V2_PHONE_MAX_LENGTH = 50

  IRIS_JWT_ALGO = 'HS256'.freeze
  ATTRIBUTES_FOR_AUDIT_LOG = %w( name email string_uc02 description ).freeze # refering last_name attribute by its column name so as to avoid race during class load.
  FRESHID_USER_ATTRIBUTES = [:email, :first_name, :middle_name, :last_name, :phone, :mobile, :job_title, :company_name]

  FRESHID_USER_ATTRIBUTES_V2 = %i(email first_name last_name phone mobile job_title time_zone language alias)

  TRUE_POSSIBILITIES = ["1", true, "true"].freeze

  MODEL_CHANGES_FRESHID_V2_ATTRIBUTES = [:name, :phone, :mobile, :time_zone, :language, :job_title, :string_uc02].freeze

  FRESHID_PROFILE_IMAGE_SIZE_MAP = { small: 'THUMBNAIL', thumb: 'SMALL', medium: 'LARGE', original: 'ORIGINAL' }.freeze

  FRESHID_LANGUAGE_MAPPING = {
      'en-US': 'en',
      'de-DE': 'de',
      'fr-FR': 'fr',
      'it-IT': 'it',
      'nl-NL': 'nl',
      'es-ES': 'es',
      'pl-PL': 'pl',
      'pt-PT': 'pt-PT',
      'ca-ES': 'ca',
      'zh-CN': 'zh-CN',
      'zh-TW': 'zh-TW',
      'cs-CZ': 'cs',
      'da-DK': 'da',
      'et-EE': 'et',
      'fi-FI': 'fi',
      'he-IL': 'he',
      'hu-HU': 'hu',
      'id-ID': 'id',
      'ja-JP': 'ja-JP',
      'ko-KR': 'ko',
      'lv-LV': 'lv-LV',
      'no-NO': 'nb-NO',
      'pt-BR': 'pt-BR',
      'ro-RO': 'ro',
      'ru-RU': 'ru-RU',
      'sk-SK': 'sk',
      'sl-SI': 'sl',
      'es-MX': 'es-LA',
      'sv-SE': 'sv-SE',
      'th-TH': 'th',
      'tr-TR': 'tr',
      'uk-UA': 'uk',
      'vi-VN': 'vi',
      'ar-SA': 'ar',
      'cy-GB': 'cy-GB',
      'hr-HR': 'hr'
  }.freeze

  FRESHID_LANGUAGE_MAPPING_INVERT = FRESHID_LANGUAGE_MAPPING.invert.freeze

  DELEGATION_ALLOW_PARAMS = %w(delegatee_id start_date end_date notes).freeze
  DELEGATION_UPDATE_ALLOW_PARAMS = %w(end_date notes).freeze

  SINGLE_USER_CNT = 1

  CONSECUTIVE_FAILED_LOGIN_ATTEMPTS = 10

  PLATFORM_CACHE_EXPIRY = 60.days.to_i

  AGENT_EXPORT_TYPE = "Agent Export"
  class_methods do
    def freshid_user_attributes_const
      if Account.current.freshid_org_v2_enabled?
        ::User::FRESHID_USER_ATTRIBUTES_V2
      else
        (::User::FRESHID_USER_ATTRIBUTES_V2 - [:time_zone, :language]).freeze
      end
    end
  end
  end
end
