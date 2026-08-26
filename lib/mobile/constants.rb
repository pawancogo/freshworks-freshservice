module Mobile::Constants

  MOBILE_USER_TYPE = {
    :Agent => :AGENT,
    :Requester => :REQUESTER
  }

  MOBILE_EMAIL_TEMPLATE = {
    "service_request_approval" => Itil::EmailNotification::SERVICE_REQUEST_APPROVAL 
  }

  MOBILE_TYPE_ANDROID = 0
  MOBILE_TYPE_IOS = 1

  MOBILE_API_RESULT_SHA_FAIL=0
  MOBILE_API_RESULT_SUCCESS=1
  MOBILE_API_RESULT_UNSUPPORTED=2
  MOBILE_API_RESULT_PARAM_FAILED=3

  NONCE = "nonce".freeze
  APK_PACKAGE_NAME = "apkPackageName".freeze
  DEFAULT_APK_PKG_NAME = "com.freshservice.helpdesk".freeze
  TIMESTAMP_MS = "timestampMs".freeze
  CTS_PROFILE_MATCH = "ctsProfileMatch".freeze
  BASIC_INTEGRITY = "basicIntegrity".freeze
  TIME_LIMIT = 60000
  TIME_CONSTANT = 1000

  ANDROID_MOBILE_APP_DOWNLOAD_LINK = "https://play.google.com/store/apps/details?id=com.freshservice.helpdesk".freeze
  IPHONE_MOBILE_APP_DOWNLOAD_LINK = "https://apps.apple.com/in/app/freshservice/id891265220".freeze

  TODO_ITEM_MAP = {
    "Helpdesk::Ticket" => {:attr => "helpdesk_ticket", :column => :due_by, :name => :ticket},
    "Itil::Change" => {:attr => "change", :column => :planned_end_date,  :name => :change},
    "Itil::ItTask" => {:attr => "it_task", :column => :due_date,  :name => :task}
  }

  TODO_TYPES = [:day_todo, :overdue_todo]

  START_DATE = "2000-01-01T00:00:00+0000"

  #PlayIntegrity Changes
  NONCE_DOMAIN_CONST = "freshservicecom".freeze
  CIRCUIT_BOX_ERRORS = [Circuitbox::ServiceFailureError, Circuitbox::OpenCircuitError].freeze
  DECODE_URL = "https://playintegrity.googleapis.com/v1/#{DEFAULT_APK_PKG_NAME}:decodeIntegrityToken".freeze
  SECRETS_PATH = "#{Rails.root}/config/google_play_secrets.json".freeze
  PLAY_INTEGRITY_SCOPE = "https://www.googleapis.com/auth/playintegrity".freeze

  TICKET_MOBILE_FILTERS = [:overdue, :due_today, :on_hold, :open, :new].freeze

  TODO_ENTITIES_INCLUDES = {
    ticket: %w[requester ticket_status responder group department],
    task: %i[assigned_to parent_id],
    change: %w[change_status group agent department requester]
  }.deep_freeze

  INDEXED_SUPPORTED_MOBILE_AGENTS = [ "#{AppConfig['app_name']}_Native_Android", "#{AppConfig['app_name']}_Native_iOS", "#{AppConfig['app_name']}_Intune_Android", "#{AppConfig['app_name']}_Intune_iOS", "#{AppConfig['app_name']}_SDK_Android", "#{AppConfig['app_name']}_SDK_iOS" ].freeze
end
