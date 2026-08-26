
# frozen_string_literal: true
class Workspace
  module Constants
    extend ActiveSupport::Concern

  SETUP = '/a/signup/ws-setup'
  API_SIGNUP = '/api/_/workspaces/signup'

  WORKSPACE_STRATEGY_TYPES = { workspace: 1, client: 2 }.with_indifferent_access.freeze
  MSP_WORKSPACE_TYPE = 'MSP'
  ESM_WORKSPACE_TYPE = 'ESM'
  # State inactive is for MSP mode
  WORKSPACE_STATE = {
    draft: 0,
    active: 1,
    archived: 2,
    inactive: 3
  }

  PERMITTED_PARAMS = [:name, :description, :primary, :state, :template_type, :seed_data, :restricted, :email_domains, preferences: {},
                      workspace_strategy_attributes: [:id, :strategy_type, meta_data: {}], approval_module_mappings_attributes: [:actionable_method, :approval_status]]

  WORKSPACE_LOGO =  [:workspace_logo]
  WORKSPACE_LOGO_HASH =  [workspace_logo: {}]

  WS_PRIVILEGE = 'workspace_privilege'
  WORKSPACE_STATE_BY_ID = WORKSPACE_STATE.invert.freeze

  WORKSPACE_RELATION_HAS_ACCESS_TO = 'HAS_ACCESS_TO'
  WORKSPACE_RELATION_BELONGS_TO = 'BELONGS_TO'

  DEFAULT_INDEX_FIELDS = []

  TEMPLATE_TYPE = {
    global: 0,
    it: 1,
    hr: 2,
    facilities: 3,
    finance: 4,
    legal: 5,
    all_purpose: 6,
    blank_template: 7
  }

  ALLOWED_TEMPLATE_TYPES = TEMPLATE_TYPE.except(:blank_template, :global).keys + [:marketing] # marketing is just for validation, lands on all_purpose.

  WORKSPACE_BLANK_TEMPLATE = TEMPLATE_TYPE[:blank_template]
  PREFERENCES = [:personalized_email_replies, :disable_agent_forward, :email_spam_enabled, :reply_to_based_tickets, :remove_quoted_text, :ws_specific_email_notifications]

  TEMPLATE_TYPE_BY_ID = TEMPLATE_TYPE.invert.freeze

  WORKSPACE_GLOBAL_TEMPLATE = TEMPLATE_TYPE[:global]

  ARCHIVED_STATE = WORKSPACE_STATE[:archived]
  ACTIVE_STATE = WORKSPACE_STATE[:active]
  DRAFT_STATE = WORKSPACE_STATE[:draft]
  INACTIVE_STATE = WORKSPACE_STATE[:inactive]

  WORKSPACE_FILTERABLE_STATES = WORKSPACE_STATE.select { |_, value| value.in?([WORKSPACE_STATE[:active], WORKSPACE_STATE[:inactive]]) }

  # Global Workspace which is workspace zero and other workspaces 25 (User defined Workspaces) + 1 (Global Workspace)
  WORKSPACE_LIMIT = 25
  WORKSPACE_LIMIT_IN_AGENT_IMPORT = 5
    MSP_TO_ITSM_PORTAL_HARD_MAX = 50
    MSP_TO_ITSM_EXTENDED_WORKSPACE_LIMIT = 50

  WORKSPACE_USER_ADDITION_LIMIT = 5

  GLOBAL_WORKSPACE_DISPLAY_ID = 1
  WORKSPACE_DISPLAY_ID_ZERO = 0
  PRIMARY_WORKSPACE_DISPLAY_ID = 2

  SINGLE_WORKSPACE_LENGTH = 2
  MULTI_WORKSPACE_LENGTH = 3

  DEFAULT_LOGO_ID = 2

  WORKSPACE_RETENTION_PERIOD = 2.months

  NEW_ROLES_FIXTURE = %w(001a 001b)
  SAMPLE_FIXTURE = %w(845 875 915 950)
  CHANGE_MANAGEMENT_FIXTURE = %w(960)
  MAIN_FIXTURES = %w(812 813 814 016 017)
  ADMIN_FIXTURES = %w(010 042 070 080 092 890 900 952 970 975 955)
  TPCR_FIXTURES = %w(908 041 950 813 814 875 845 945 915 917 980)
  GROUPS_FIXTURES = %w(014)
  WORKSPACE_EMAIL_NOTIFICATIONS = %W(830 040 995)

  WORKSPACE_SKIP_LIST = ( NEW_ROLES_FIXTURE + MAIN_FIXTURES + TPCR_FIXTURES + ADMIN_FIXTURES + GROUPS_FIXTURES + CHANGE_MANAGEMENT_FIXTURE + WORKSPACE_EMAIL_NOTIFICATIONS ).uniq

  GLOBAL_WORKSPACE_NAME = I18n.t('js_translations.workspace.global_settings.admin_name')

  MAIN_FIXTURES_PATH = 'db/fixtures/workspaces'
  MAJOR_INCIDENT_FIXTURE_PATH = %w[10961w_mi_fixture.rb]
  WORKSPACE_PATHS = (['db/itil/fixtures/workspaces'] + %w[itil solution ticket offboarding reference_form intelligent_assignment problem change].each_with_object([]) { |component, paths| paths.push("components/#{component}/db/fixtures/workspaces") }).freeze # rubocop:disable Cop/CopDisableFinder, Layout/IndentationConsistency, Layout/IndentationWidth
  # Since the majority of the fixtures have been relocated from Inline to BG, Blank workspace fixture is handled separtedly via populate_blank_ws_seed based on seed_template_data with Inline seeding
  BLANK_WORKSPACE_FIXTURES = %w[10008w_ticket_types.rb 10020w_groups.rb 10042w_canned_response.rb 10070w_scoreboard.rb 10089w_email_notifications.rb 10090w_itil_email_notification.rb 10092w_configs.rb 10100w_purchase_order_notifications.rb 10110w_ocs_email_notifications.rb 10160w_wf_filter.rb 10945w_itil_shared_picklist_values.rb 10844w_change_management.rb 10961w_mi_fixture.rb 10965w_status_page_email_notifications.rb 10892w_document_template.rb 11100w_service_catalog_reference_forms.rb]

  WORKSPACE_SANDBOX_FIXTURES = %w[10002w_priority_matrix.rb 10070w_scoreboard.rb 10160w_wf_filter.rb 10089w_email_notifications.rb 10042w_canned_response.rb 10100w_purchase_order_notifications.rb 10090w_itil_email_notification.rb 10970w_employee_onboarding_template.rb 10980w_purchase_order.rb 10990w_onboarding_kits.rb] + Itil::FeatureConstants::EMP_OFFBOARDING_FIXTURES
  SANDBOX_MAIN_FIXTURES = %w[045_email_notification.rb 060w_wf_filter.rb 920_itil_wf_filters.rb 021_solutions.rb 809_vendor_form.rb 812_purchase_order_forms.rb 813_purchase_order_email_notification.rb 914_cmdb_contract_types.rb 916_sam_form.rb 940_ad_user_field_mappings.rb 965_employee_onboarding_forms.rb 990_fr_project_email_notifications.rb 991_time_sheet_form.rb 825_cmdb_relationships.rb 919_discovery_registration_secrets.rb 873_config_item_sources.rb]
  FIRST_IT_WS_FIXTURES = %w[10970w_employee_onboarding_template.rb 10980w_purchase_order.rb 10982w_sample_ci.rb 10985w_sam.rb 10986w_cmdb_contract.rb 10990w_onboarding_kits.rb]

  WORKSPACE_SANDBOX_FIXTURE_PATH = %w[db/fixtures/workspaces db/itil/fixtures/workspaces components/itil/db/fixtures/workspaces components/solution/db/fixtures/workspaces components/ticket/db/fixtures/workspaces components/offboarding/db/fixtures/workspaces]

  ITIL_WORKSPACE_FIXTURE_PATHS = ::Itil::FeatureConstants::FIXTURE_PATHS + %w[db/fixtures/workspaces db/itil/fixtures/workspaces]

  TEMPLATE_DEFAULT_REQUEST_TYPES = {
    it: TicketConstants::SERVICE_REQUEST,
    hr: TicketConstants::CASE,
    facilities: TicketConstants::CASE,
    finance: TicketConstants::REQUEST,
    legal: TicketConstants::REQUEST,
    all_purpose: TicketConstants::REQUEST,
    blank_template: TicketConstants::REQUEST
  }

  MORE_THAN_ONE_WS_LENGTH = 2

  WORKSPACE_LOGO_EXPIRY = 7.days.to_i
  # Since the account_workspace_logos key holds the CDN URL of the workspace with an expiry of 7 days, set the expiry of account_workspace_logos key to 6 days.
  ACCOUNT_WORKSPACE_LOGO_EXPIRY = 6.days.to_i
  BUSINESS_WORKSPACE_FEATURES = ::AccountFeatures::ALL_ACCOUNT_FEATURES - ::AccountFeatures::IT_WORKSPACE_ONLY_FEATURES

  WORKSPACE_FIXTURES =  WORKSPACE_PATHS.each_with_object([]) { |dir, array| array.push(*Dir.entries("#{Rails.root}/#{dir}").select { |f| f =~ /.rb$/ }) }
  EMPTY_STATES_FIXTURES = %w[10750w_tickets.rb 10908w_service_requests.rb 10845w_pcr_modules.rb 10980w_purchase_order.rb 10022w_solution_articles.rb 10985w_sam.rb 10986w_cmdb_contract.rb 10982w_sample_ci.rb]
  INDUSTRY_FIXTURES_PATH = ['db/fixtures/industry']

  # Default risk threshold (Low: 0-25, Medium: 26-50, High: 51-75, Very High: 76-100)
  DEFAULT_CHANGE_RISK_MAPPING = { 1 => [0, 25], 2 => [26, 50], 3 => [51, 75], 4 => [76, 100] }.freeze # rubocop:disable Cop/CopDisableFinder, Layout/IndentationConsistency, Layout/IndentationWidth

  DEFAULT_ORDER = 'created_at'
  DEFAULT_ORDER_TYPE = 'asc'
  ES_SOURCE = 'es'
  FALLBACK_SOURCE = 'fallback'

  class_methods do
    def global_workspace_name
      I18n.t('js_translations.workspace.global_settings.admin_name')
    end
  end

  #DEFAULT_FIXTURES = %w[001w_ticket_fields.rb 002w_itil_shared_picklist_values.rb 006w_email_notifications.rb 830w_itil_email_notification.rb 013w_business_calendar.rb 009w_sla_policies.rb 007w_groups.rb 960w_change_management.rb]
end
end
