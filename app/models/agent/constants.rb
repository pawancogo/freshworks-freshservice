class Agent
  module Constants
    extend ActiveSupport::Concern
    API_OPTIONS = { 
      except: [:account_id, :google_viewer_id, :license_type, :agent_type],
      include: { 
        user: { 
          only: [:id, :name, :email, :created_at, :updated_at, :job_title, :active,
                    :phone, :mobile, :description, :time_zone, :deleted,
                    :helpdesk_agent, :external_id, :language, :address],
          methods: [:last_active, :time_format, :custom_field, :vip_user] # User API_OPTIONS method keys are getting included if methods is not defined here.
        }
      }
    }

    SUPPORT_AGENT_TYPE = 1
    FRESHWORKS_AGENT_TYPE = 2
    AI_AGENT_TYPE = 3
    DEFAULT_AGENT_TYPE_OPTIONS = {
      support_agent: [:support_agent, 'support_agent', SUPPORT_AGENT_TYPE],
      freshworks_agent: [:freshworks_agent, 'freshworks_agent', FRESHWORKS_AGENT_TYPE]
    }
    AGENT_TYPE_NAMES = DEFAULT_AGENT_TYPE_OPTIONS.values.map { |i| i[0].to_s }
    AGENT_TYPES_ENUM = Hash[DEFAULT_AGENT_TYPE_OPTIONS.values.map { |i| [i[0], i[2]] }]

    # This constants suffix should be removed when old_sandbox flag cleanup
    DEFAULT_EXPORT_FIELDS_HR_DATA_MGMT = %w( deleted ).freeze

    DEFAULT_EXPORT_FIELDS = %w( deleted first_name last_name email ).freeze

    EXPORT_LICENSE_TYPE = %w( license_type ).freeze

    # This constants suffix should be removed when old_sandbox cleanup
    OTHER_DEFAULT_EXPORT_FIELDS_HR_DATA_MGMT = %w( occasional location_name department_names_csv ).freeze

    OTHER_DEFAULT_EXPORT_FIELDS = %w( occasional job_title phone mobile location_name department_names_csv department_head reporting_manager address ).freeze

    EXPORT_MEMBER_OF = %w( member_of).freeze

    EXPORT_OBSERVER_OF = %w( observer_of ).freeze

    GAMIFICATION_EXPORT_FIELDS = %w( agent_level ).freeze

    EXPORT_TIMEZONE = %w( time_zone ).freeze

    EXPORT_TIME_FORMAT = %w( time_format ).freeze

    EXPORT_VIP_USER = %w( vip_user ).freeze

    EXPORT_API_KEY_ENABLEMENT_STATUS = %w( api_key_enabled ).freeze

    EXPORT_LANGUAGE = %w( language ).freeze

    EXPORT_ROLES_AND_SCOPES = %w(roles_scope).freeze

    EXPORT_LAST_ACTIVE = %w( last_active_on).freeze

    EXPORT_WORKSPACES = %w( workspaces).freeze

    EXPORT_DESCRIPTION = %w( description).freeze

    EXPORT_APPROVAL_KEYS = %w(member_of_pending_approval observer_of_pending_approval)

    EXPORT_FREDDY_COPILOT_LICENSE = %w( freddy_copilot_license).freeze

    EXPORT_BELONGS_TO_CLIENT = %w( belongs_to_client ).freeze

    AGENT_FRESHID_FIELDS = [:name, :string_uc02, :first_name, :last_name, :job_title, :mobile, :phone].freeze

    AGENT_FRESHID_ADDITION_V2_FIELDS = [:language, :time_zone].freeze

    AGENT_FIELDS_FOR_ALL = { first_name: { label: 'user.first_name', dom_type: :text, field_type: ::Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:text] },
                             last_name: { label: 'user.last_name', dom_type: :text, field_type: ::Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:text] },
                              email: { label: 'user.email', dom_type: :email, field_type: ::Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:email] },
                              job_tile: { label: 'user.title', dom_type: :text, field_type: ::Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:text] },
                              work_phone: { label: 'user.work_phone', dom_type: :phone_number, field_type: ::Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:phone_number] },
                              mobile_phone: { label: 'user.mobile_phone', dom_type: :phone_number, field_type: ::Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:phone_number] },
                              location:{ label: 'user.location', dom_type: :dropdown, field_type: ::Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:dropdown]},
                              department:{ label: 'user.department', dom_type: :text, field_type: ::Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:text]},
                              department_head: { label: 'user.department_head', dom_type: :checkbox, field_type: ::Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:checkbox] },
                              reporting_manager: { label: 'user.reporting_manager', dom_type: :text, field_type: ::Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:text] },
                              address: { label: 'user.address', dom_type: :paragraph, field_type: ::Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:paragraph] }
    }.freeze
    AGENT_TIME_FORMAT = { time_format: { label: 'account.time_format.label', dom_type: :dropdown, field_type: ::Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:dropdown]} }.freeze
    AGENT_TIME_ZONE = { time_zone: {label: 'account.time_zone', dom_type: :dropdown, field_type: ::Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:dropdown]} }.freeze
    AGENT_LANGUAGE = { language: {label: 'account.language', dom_type: :dropdown, field_type: ::Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:dropdown]}  }.freeze
    AGENT_GAMIFICATION = { level: {label: 'level_label',dom_type: :dropdown, field_type: ::Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:dropdown] } }.freeze
    AGENT_DESCRIPTION = { description: {label: 'user.description', dom_type: :paragraph, field_type: ::Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:paragraph] } }.freeze
    AGENT_MANDATORY_FIELDS = [:name, :email, :occasional, :roles].freeze
    AGENT_PROFILE_MANDATORY_FIELDS = [:name, :email].freeze
    AGENT_NON_EDITABLE_FIELDS =  [:email].freeze
    DEFAULT_FIELDS_ORDERING = %w(email first_name last_name job_title phone mobile time_zone language time_format vip_user location_id description department department_head change_department_head reporting_manager address description)
    AGENT_VIP_FIELD = { vip_user: { label: 'user.vip_user', dom_type: :checkbox, field_type: ::Catalog::ItemFormField::FIELD_TYPE_KEYS_BY_TOKEN[:checkbox] } }.freeze
    LICENSE_TYPE_MAPPING = { it_agent: 'it', business_agent: 'business' }.deep_freeze
    LICENSE_TYPE_REVERSE_MAPPING = LICENSE_TYPE_MAPPING.invert.deep_freeze
    LICENSE_TYPE_REVERSE_MAPPING_STR_VALUES = LICENSE_TYPE_MAPPING.invert.transform_values(&:to_s).deep_freeze
    # updating the below fields will clear agents_from_cache
    AGENT_CACHE_CLEAR_ATTRIBUTES = %w(license_type occasional work_schedule_id).freeze
    AVAILABILITY_UPDATE_MODES = { manual: 1, scheduled: 2 }.freeze
  end
end
