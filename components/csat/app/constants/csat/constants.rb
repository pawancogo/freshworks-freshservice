# frozen_string_literal: true

module Csat
  module Constants
    DEFAULT_FRESH_ID = 0
    STATUS_ACTIVE_SURVEYS = %w(ACTIVE)
    STATUS_DRAFT_SURVEYS = %w(DRAFT)
    STATUS_PAUSE_SURVEYS = 'PAUSE'
    ACTIVE = 'ACTIVE'
    STATUS_ACTIVE_PAUSE_SURVEYS = STATUS_ACTIVE_SURVEYS | [STATUS_PAUSE_SURVEYS]
    STATUS_ACTIVE_PAUSE_DRAFT_SURVEYS = STATUS_ACTIVE_PAUSE_SURVEYS | STATUS_DRAFT_SURVEYS

    MAX_SURVEY_LIMIT = 100
    TENANT_RETRY_SLEEP_TIME = 1.minute
    HTTPS = 'https'
    MAX_RETRY_WORKER_COUNT = 2

    # survey privileges map
    PRIVILEGES_MAP = {
      'Create' => [:create_surveys],
      'View' => [:view_surveys],
      'Update' => [:edit_surveys],
      'Delete' => [:delete_surveys],
      'Collector_View' => [:view_triggers],
      'Collector_Create' => [:create_triggers, :edit_triggers],
      'Collector_Update' => [:create_triggers, :edit_triggers],
      'Collector_Delete' => [:delete_triggers]
    }.freeze

    RISK_SURVEY_PRIVILEGES_MAP = {
      'Create' => [:create_change_risk_survey],
      'View' => [:view_change_risk_survey],
      'Update' => [:edit_change_risk_survey],
      'Delete' => [:delete_change_risk_survey]
    }.freeze

    MODULE_CONFIG = {
      risk: {
        survey_module: 'risk',
        privileges_map: RISK_SURVEY_PRIVILEGES_MAP
      }
    }.freeze

    GLOBAL_PRIVILEGES = %w[View Collector_View Collector_Create Collector_Update]

    # Survey Trigger
    MODULE_TYPES = { ticket: 1 }
    SLACK_CHANNEL = 'SLACK'.freeze
    TEAMS_CHANNEL = 'TEAMS'.freeze
    ALLOWED_CHANNEL_TYPES = (%w[EMAIL PORTAL EMAIL_EMBED] + [TEAMS_CHANNEL, SLACK_CHANNEL]).freeze
    MAX_REGULATION_COUNT = 100
    REGULATION_EXPIRY_LIMIT = 365
    MAX_DESC_LENGTH = 1000
    MAX_SURVEY_TRIGGER_LIMIT = 10 # Max limit per survey
    PORTAL_CONTENT_MAX_LIMIT = 60
    TRIGGER_BATCH_LIMIT = 50
    PER_PAGE = 100

    CREATE_FIELDS = [
      :name, :description, :trigger_type, :survey_id,
      :survey_link_expiry_in_days,
      { channels: [:id, :type, :deleted, :portal_content, :button_placeholder_content] },
      { survey: [:id, :name, :state, :workspace_id, :api_name] },
      { condition_data: [ :all, :any ] },
      { regulate: [:count, :expiry] },
      { reminder_days: [] },
      { schedule: [:start_date, :interval, :frequency, :schedule_time, :day_list, :week_occurrence, :month_occurrence, :ends_after, :end_date] },
    ]

    WEB_APP = 'WEB_APP'
    PORTAL_CHANNEL = 'PORTAL'
    EMAIL_EMBED_CHANNEL = 'EMAIL_EMBED'
    EMAIL_CHANNEL = 'EMAIL'
    EMAIL_EMBED = 'Email Embed'

    TICKET = 'ticket'
    USER = 'user'

    # audit log constants
    # TODO once we got API from survey serv team, need to remove below constants
    WEEKS = 'weeks'
    MONTHS = 'months'
    REPEAT_SURVEY_EVENT_CONSTANT = [:interval, :frequency, :schedule_time]
    TRIGGER_ON_OR_CONSTANT = [:week_occurrence, :month_occurrence]
    END_DATE_AFTER_CONSTANT = [:end_date, :ends_after]
    START_FROM_CONSTANT = [:start_date]
    CATALOG_CONSTANT = %w[requested_parent_catalog_item requested_parent_catalog_category department_ids]
    LANGUAGE_CRUD_PAYLOAD = %[survey_language_enable survey_language_disable survey_default_language_update]
    OTHER_CHOICE_DROPDOWN = 'Add "Others" as a choice with a comment box'
    CSAT_DASHBOARD = 'Use this data in the CSAT dashboard'
    NPS_DASHBOARD = 'Use this data in the NPS dashboard'
    RATING_DASHBOARD = 'Assign score for choices'
    DISPLAY_TYPE = 'Display type'

    SURVEY_PROPERTIES = {
      'progress_bar' => 'Progress bar',
      'scoring' => 'Score (%)'
    }

    SURVEY_DESIGN_SETTING_MAPPING = {
      'survey_title' => 'Survey title',
      'show_logo' => 'Show logo',
      'logo' => 'Logo',
      'favicon' => 'Favicon',
      'survey_background' => 'Survey background',
      'header_alignment' => 'Horizontal alignment',
      'survey_layout' => 'Survey layout',
      'branch_separate_page' => 'Show branching questions on separate pages',
      'question_mobile_alignment' => 'Question mobile alignment',
      'question_desktop_alignment' => 'Question desktop alignment'
    }

    SURVEY_ACTION_BUTTON_PROPERTIES_MAPPING = {
      'next' => 'Next',
      'submit' => 'Submit',
      'clear_selection' => 'Clear selection',
      'skip' => 'Skip',
    }

    PAGE_MAPPING = {
      'name' => 'Page identifier',
      'title' => 'Title',
      'description' => 'Description',
      'all_questions_required' => 'Mark all question in this page as mandatory'
    }

    QUESTION_VALUE_MAPPING = {
      'ascending' => 'Low to high',
      'descending' => 'High to low',
      'edges' => 'Show only low and high labels',
      'all' => 'Show all labels',
      'none' => 'Do not show lables'
    }.freeze

    TEXT_QUESTION_MAPPING = {
      'text_type' => 'Textbox type'
    }

    MESSAGE_QUESTION_MAPPING = {
      'button_text' => 'Button text'
    }

    NUMBER_QUESTION_MAPPING = {
      'decimal' => 'Allow decimal',
      'decimal_point' => 'Decimal points',
    }

    DROP_DOWN_QUESTION_MAPPING = {
      'choices' => 'Choices',
      'scoring_enabled' => 'Assign score for choices',
      'display_format' => 'Display format',
      'othersRequired' => 'Make comment mandatory'
    }

    COMMON_QUESTION_MAPPING = {
      'required' => 'Make this question mandatory',
      'question_hint' => 'Question Hint',
      'title' => 'Question identifier',
      'text' => 'Question text',
      'footer_text' => 'Question hint text'
    }.freeze

    RANGE_QUESTION_MAPPING = {
      'type_variant' => 'Rating type',
      'order' => 'Scale order',
      'type' => 'Button style',
      'shape' => 'Button shape',
      'point_scale' => 'Point scale',
      'rating_labels' => 'Rating labels',
      'weightage' => 'Scoring',
      'preference' => 'Display rating labels',
      'scoring_enabled' => 'Assign score for choices',
      'scale_starts_from' => 'Scale starts from'
    }.freeze

    DATE_TIME_QUESTION_MAPPING = {
      'allow_future_date' => 'Allow only future date',
      'time_zone' => 'Time zone',
      'time_format' => '24 hours time format',
      'question_format' => 'Format',
      'format' => 'Date format'
    }

    BOOLEAN_QUESTION_MAPPING = {
      'type_variant' => 'Rating type',
      'scoring_enabled' => 'Assign score for choices',
      'preference' => 'Show label',
      'order' => 'Reverse rating order',
      'reverse_rating_order' => 'Reverse rating order',
      'rating_labels' => 'Rating labels'
    }

    BOOLEAN_QUESTION_VALUE_MAPPING = {
      'ascending' => false,
      'descending' => true,
      'all' => true,
      'none' => false,
      'true' => true,
      'false' => false,
    }

    THANKYOU_QUESTION_MAPPING = {
      'show_review_links' => 'Show review links',
      'show_social_links' => 'Show social links',
      'show_custom_button' => 'Show custom button',
      'redirectUrl' => 'Redirect to',
      'redirectDelay' => 'Redirect after',
      'redirect_url' => 'Redirect to',
      'redirect_delay' => 'Redirect after',
      'header_text' => 'Header text',
      'image_url' => 'Thank-you image'
    }.freeze

    # response constants
    RESPONSE_COMPLETE = 'COMPLETE'
    RESPONSE_STATUS = 'status'
    DETAILED_RESPONSE_SCORE = 'detailed_response_score'
    CUMULATIVE_GIVEN_SCORE = 'cumulative_given_score'
    CUMULATIVE_MAX_SCORE = 'cumulative_max_score'
    RESPONSE_SCORING_GROUP = 'scoring_group'
    RATING_GROUP = 'rating_group'
    NPS_RATING_GROUP = 'nps_rating_group'
    CSAT_RATING_GROUP = 'csat_rating_group'

    TICKET_FIELD = 'Ticket fields'
    USER_FIELD = 'User fields'

    UPDATE_FIELDS = CREATE_FIELDS

    QUICK_ASSIGN_FIELDS = [:active]

    DELETE_CHANNELS_FIELDS = ApiConstants::DEFAULT_INDEX_FIELDS | ApiConstants::WORKSPACE_FIELD | [:trigger_id, :survey_id, channel_ids: []]

    ALLOWED_FILTER_FIELDS = %w(trigger_type created_at trigger_created_by survey_id name active)

    IDENTIFY_CONTACT_FIELDS = %w(id transaction_id contact_id)
    BULK_CONTACTS_FIELDS = [:_links, [contacts: IDENTIFY_CONTACT_FIELDS]].freeze
    USER_DEFAULT_CHECKBOX_FIELDS = %w(vip_user department_head change_department_head)

    FILTER = 'filter'
    ALL = 'all'
    SCHEDULED = 'scheduled'
    MAX_TRIGGER_LIMIT = 'max_trigger_limit'

    SEARCH_SURVEY_FIELDS = ApiConstants::DEFAULT_SEARCH_FIELDS | ApiConstants::WORKSPACE_FIELD | [:page, :per_page, :qf]
    PLACEHOLDERS_SURVEY_FIELDS = ApiConstants::DEFAULT_PARAMS | ApiConstants::WORKSPACE_FIELD | [FILTER]

    AUDIENCE_MAPPING = {
      'users' => :users,
      'agents' => :technicians
    }

    SURVEY_SERV_LANAGUAGE_MAP = {
      'zh-CN' => 'zh-cn',
      'ja-JP' => 'ja',
      'lv-LV' => 'lv',
      'nb-NO' => 'no',
      'pt-BR' => 'pt-br',
      'pt-PT' => 'pt-pt',
      'es-LA' => 'es-la',
      'ru-RU' => 'ru',
      'sv-SE' => 'sv',
      'zh-TW' => 'zh-tw',
      'cy-GB' => 'cy'
    }

    SURVEYSERV_ENPOINTS = {
      tenants: '/tenants',
      tenants_mine: '/tenants/mine',
      tenants_transfer_org: '/tenants/transferOrg',
      sessions: '/sessions',
      user_session: '/sessions/users/%{userId}',
      surveys: '/surveys',
      surveys_search: '/surveys/search',
      surveys_count: '/surveys/count',
      survey_detail: '/surveys/%{surveyId}',
      surveys_bulk: '/surveys/bulk',
      survey_translations: '/surveys/%{surveyId}/translations',
      survey_translation_language: '/surveys/%{surveyId}/translations/%{language}',
      survey_upload_image: '/surveys/%{surveyId}/%{imageType}/upload-image',
      survey_activate: '/surveys/%{surveyId}/activate',
      survey_pause: '/surveys/%{surveyId}/pause',
      survey_collectors: '/surveys/%{surveyId}/collectors',
      survey_collectors_bulk: '/surveys/%{surveyId}/collectors/bulk',
      survey_collector: '/surveys/%{surveyId}/collectors/%{surveyCollectorId}',
      activate_survey_collector: '/surveys/%{surveyId}/collectors/%{surveyCollectorId}/activate',
      pause_survey_collector: '/surveys/%{surveyId}/collectors/%{surveyCollectorId}/pause',
      surveys_email_embed: '/surveys/email-embed',
      adhoc_trigger: '/surveys/%{surveyId}/collectors/%{surveyCollectorId}/contacts/%{contactId}/triggers',
      survey_response: '/surveys/%{surveyId}/responses/%{responseId}',
      survey_collector_email_template: '/surveys/%{surveyId}/collectors/%{surveyCollectorId}/email-template',
      survey_question_upload_image: '/surveys/%{surveyId}/questions/%{questionId}/upload-image',
      survey_question: '/surveys/%{surveyId}/questions/%{questionId}',
      audit_log_translations: '/surveys/translations/translate-keys'
    }.freeze

    # Channel service constants
    UPDATE = 'update'.freeze
    ACTIVATE = 'activate'.freeze
    PAUSE = 'pause'.freeze
    DISABLE = 'disable'.freeze
    HTTP_PUT = 'put'.freeze
    HTTP_GET = 'get'.freeze
    HTTP_POST = 'post'.freeze
    HTTP_DELETE = 'delete'.freeze
    HTTP_PATCH = 'patch'.freeze
    TRANSACTION_CREATE = 'transaction_create'.freeze
    SCHEDULED_CREATE = 'scheduled_create'.freeze

    # Schedule survey constants
    SCHEDULE_FREQUENCY = %w[days weeks months].freeze
    DAY_LIST = %w[SUNDAY MONDAY TUESDAY WEDNESDAY THURSDAY FRIDAY SATURDAY].freeze
    WEEK_OCCURRENCE = %w[1 2 3 4 last].freeze
    MAX_DAYS = MAX_DAYS_CUTOFF = 365
    MAX_WEEKS = MAX_WEEKS_CUTOFF = 52
    MAX_MONTHS = 12
    MAX_MONTHS_CUTOFF = 24
    MAX_DAYS_IN_MONTH = 31

    ENTITY_NAME_TO_ID_MAPPING = {
      'agent'      => 'responder_id',
      'department' => 'department_id',
      'group'      => 'group_id'
    }.freeze

    TRACKED_TICKET_ATTRIBUTES = %w[responder_id group_id status ticket_type].freeze

    MANUALLY_SELECTED = 'agent_manually'
    ALL_REPLIES = 'add_replies'

    # Survey consumer payloads
    SURVEY_PAYLOAD_TYPES = %w[survey_deleted survey_state_change response_updated survey_created survey_updated survey_language_enable survey_language_disable survey_language_remove survey_language_add teams_trigger slack_trigger].freeze
    SURVEY_BATCH_SIZE = 100

    # contacts fetch
    CONTACT_FETCH_BATCH_LIMIT = 1000

    TICKET_FIELD_LOOKUP_CLASS_MAPPER = {
      department: :"Itil::Department",
      department_ids: :"Itil::Department",
      group: :Group,
      group_ids: :"Itil::RequesterGroup",
      requested_parent_catalog_item: :"Catalog::Item",
      requested_parent_catalog_category: :"Catalog::Category",
      source: :"Helpdesk::TicketSource",
      status: :"Helpdesk::TicketStatus",
      agent: :User,
      assigned_to: :User,
      location_id: :"Cmdb::Location",
      reporting_manager_id: :User,
      vendor_ids: :"Itil::Vendor",
      vendor: :"Itil::Vendor",
      role_ids: :Role,
    }

    USER_FIELD_LOOKUP_CLASS_MAPPER = {
      department_ids: :"Itil::Department",
      group_ids: :Group,
      requested_parent_catalog_item: :"Catalog::Item",
      requested_parent_catalog_category: :"Catalog::Category",
      agent: :User,
      assigned_to: :User,
      location_id: :"Cmdb::Location",
      reporting_manager_id: :User,
      role_ids: :Role,
    }

    # Default survey and trigger contents
    DEFAULT_SURVEY_NAME = 'Default Employee Satisfaction Survey'
    DEFAULT_RATING_QUESTION_NAME = 'How was the overall support experience?'
    DEFAULT_LONG_TEXT_QUESTION_NAME = 'Anything else you would like us to know?'
    DEFAULT_THANK_YOU_MESSAGE = 'Thank you for your response. Your feedback is very important to our continuous improvement.'
    DEFAULT_PORTAL_CONTENT = 'Rate your experience regarding this ticket.'
    DEFAULT_PORTAL_BUTTON_NAME = 'Take the survey'
    DEFAULT_SCHEDULED_SURVEY_NAME = 'Default NPS Survey'
    DEFAULT_SCHEDULED_NPS_QUESTION_NAME = 'How likely are you to recommend our services to a colleague or peer?'
    DEFAULT_SCHEUDLED_LONG_TEXT_QUESTION_NAME = 'What is the primary reason for your score, and how can we improve your experience?'
    DEFAULT_TRIGGER_NAME = 'Default Employee Satisfaction Trigger'
    DEFAULT_SCHEDULED_TRIGGER_NAME = 'Default NPS Trigger'

    # Scheduled trigger lookup fields that need dynamic resolution
    SCH_TRIGGER_LOOKUP_FIELDS = %w[reporting_manager_id department_ids].freeze

    # placeholder constants
    FRESHDESK_CSAT_SURVEY = 'div.freshdesk_satisfaction_survey.csat_survey'
    FRESHDESK_QUOTE_CSAT_SURVEY = '.freshdesk_quote div.freshdesk_satisfaction_survey.csat_survey'
    HTML_TAG_PATTERN = /<[^>]+>/

    # image constants
    IMAGE_TYPE_SURVEY_LOGO = 'survey-logo'
    IMAGE_TYPE_FAVICON = 'favicon'
    IMAGE_TYPE_THANK_YOU_LOGO = 'thankyou-logo'

    THEME_TYPE_NPS = 'NPS'
    DOWNGRADE_BATCH_SIZE = 100

    ALL_SURVEY_MAPPINGS = [
      SURVEY_DESIGN_SETTING_MAPPING,
      SURVEY_ACTION_BUTTON_PROPERTIES_MAPPING,
      PAGE_MAPPING,
      QUESTION_VALUE_MAPPING,
      TEXT_QUESTION_MAPPING,
      MESSAGE_QUESTION_MAPPING,
      NUMBER_QUESTION_MAPPING,
      DROP_DOWN_QUESTION_MAPPING,
      COMMON_QUESTION_MAPPING,
      RANGE_QUESTION_MAPPING,
      BOOLEAN_QUESTION_MAPPING,
      BOOLEAN_QUESTION_VALUE_MAPPING,
      THANKYOU_QUESTION_MAPPING,
      SURVEY_PROPERTIES
    ]

    SURVEY_TRANSLATION_CONSTANTS = ALL_SURVEY_MAPPINGS.inject(&:merge)

    # TTL and poll interval for the survey-response creation Redis mutex (FS-378590).
    # Used by Karafka::Csat::ResponseUpdateService and Support::V2::TicketsController.
    SURVEY_LOCK_TTL_SECONDS   = 1
    SURVEY_LOCK_POLL_INTERVAL = 0.05
  end
end
