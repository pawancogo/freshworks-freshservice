module Integrations::Constants
  APP_NAMES = {
    freshbooks: "freshbooks",
    harvest: "harvest",
    google_contacts: "google_contacts",
    "chrome-connector": "chrome-connector",
    jira: "jira",
    sugarcrm: "sugarcrm",
    workflow_max: "workflow_max",
    salesforce: "salesforce",
    logmein: "logmein",
    google_calendar: "google_calendar",
    surveymonkey: "surveymonkey",
    dropbox: 'dropbox',
    bomgar: "bomgar",
    aws: "aws",
    pagerduty: "pagerduty",
    quickbooks: 'quickbooks',
    docusign: "docusign",
    box: 'box',
    slack: "slack",
    slack_v2: "slack",
    office365: "office365",
    cti: "cti",
    jamf: "jamf",
    asset_label_designer: "asset_label_designer",
    msteams: "msteams",
    okta: 'okta',
    azure_ad: 'azure_ad',
    gsuite: 'gsuite',
    gmail: 'gmail',
    outlook: 'outlook',
    pivotal_tracker: 'pivotal_tracker',
    sfb: 'sfb',
    zoom: 'zoom'
  }

  HIDDEN_APPS = {
    freshcaller: 'freshcaller',
    freshrelease: 'freshrelease',
    freshchat: 'freshchat',
    freshdesk: 'freshdesk',
    zoom: 'zoom'
  }

  APP_CATEGORY_ID_TO_NAME = {
    10 => :custom,
    11 => :crm,
    12 => :invoicing,
    13 => :google
  }
  APP_CATEGORY_NAME_TO_ID = Hash[APP_CATEGORY_ID_TO_NAME.map{|val| [val[1], val[0]]}]

  SYSTEM_ACCOUNT_ID = 0

  GOOGLE_CONTACTS = {"provider" => "google_contacts", "app_name" => "google_contacts"}

  SERVICE_AUTH_APPS = [APP_NAMES[:docusign], APP_NAMES[:jamf], APP_NAMES[:msteams]]

  TIME_SHEET_APPS = APP_NAMES.slice(:freshbooks, :harvest, :workflow_max, :quickbooks).values.deep_freeze

  TWO_WAY_SYNC_APPS = (TIME_SHEET_APPS + APP_NAMES.slice(:jira, :office365, :pivotal_tracker, :pagerduty).values).deep_freeze

  WIDGET_APPS = (TWO_WAY_SYNC_APPS + APP_NAMES.slice(:sugarcrm, :logmein, :salesforce, :bomgar, :sfb, :cti).values).deep_freeze

  USER_SPECIFIC_APPS = %w[box google_calendar office365 gmail outlook].freeze

  AGENT_APPS = ["office365","slack"].freeze

  PORTAL_CACHE_RESET_FOR_APPS = ["screenr","google_analytics"]

  FRESHPLUG = 'freshplug'

  HIDDEN = 'hidden'

  NON_EDITABLE_APPS = %w(box-freshservice onedrive yammer).freeze

  INTEGRATION_LIST = ["pagerduty","slack"]

  SUPPORT_CLOUD_APPS = [:dropbox, :box, :google_drive]

  CLOUD_APPS = SUPPORT_CLOUD_APPS + [:one_drive]

  MSTEAMS_UPDATE_ACTIONS = [:status,:priority]

  MSTEAMS_NOTIFY_ACTIONS = [:responder_id,:group_id]

  MSTEAMS_ML_SUGGESTIONS = 'ml_suggestions'

  MSTEAMS_NOTIFICATION_SETTINGS = ["agent_updated","reply_added","note_added","status_or_priority_changed", "group_updated"]

  MSTEAMS_REQUESTER_NOTIFICATION_SETTINGS = %w[requester_ticket_reply_added requester_ticket_resolved requester_service_request_approval requester_change_approval]

  APPLICATION_LAYOUT = "application"

  MKP_APPLICATION_LAYOUT = "marketplace_application"

  GOOGLE_API_CONTACT_FIELDS = 'emailAddresses,metadata,names,addresses,phoneNumbers,organizations,biographies,memberships'

  URL_ENCODED = 'application/x-www-form-urlencoded'.freeze

  INTEGRATED_RESOURCE_PERMITTED_PARAMS = %i[remote_integratable_id local_integratable_id local_integratable_type].freeze

  # In V 7.1 the files from one drive will not have name
  ONEDRIVE_JS_V1 = "https://js.live.net/v7.1/OneDrive.js"

  # In V 7.2 issue with an callback js
  ONEDRIVE_JS_V2 = "https://js.live.net/v7.2/OneDrive.js"
end
