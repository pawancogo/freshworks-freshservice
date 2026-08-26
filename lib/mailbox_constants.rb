module MailboxConstants
  AUTHENTICATION_TYPES = [
    [:plain, 'mailbox.plain'],
    [:login, 'mailbox.login']
  ]

  EMAIL_PROVIDERS = %w[gmail outlook]

  GOOGLE_AUTHENTICATION_TYPE = "google_oauth"
  MICROSOFT_AUTHENTICATION_TYPE = "o365_oauth"
  ENCRYPTION_ALGORITHAM = 'PLAIN'
  PUBLIC_EMAIL_DOMAINS = %w(gmail.com googlemail.com yahoo.com yahoo.co.in yahoomail.com ymail.com rocketmail.com).freeze
  RATE_LIMIT_REACHED = 'tier_rate_limited'
  EMAIL_AND_BCC_SETTINGS_KEYS = %i(bcc_email personalized_email_replies reply_to_based_tickets disable_agent_forward email_spam_enabled)
  MSP_DEFAULT_MAILBOX_NAME = 'support'
  ESM_DEFAULT_MAILBOX_NAME = 'help'
  ESM_ACTIVATION_MAILBOX_NAME = 'activate'

  MS_GRAPH = 'ms-graph'
  MS_GRAPH_URL = 'graph.microsoft.com'
  MS_GRAPH_API = 'MS_GRAPH_API'
  SMTP = 'SMTP'
  IMAP = 'IMAP'

  CUSTOM_MAILBOX_FAILURE_PROTOCOLS = {
      'INCOMING' => %w[IMAP MS_GRAPH_API],
      'CUSTOM_SMTP' => %w[SMTP MS_GRAPH_API]
    }.freeze
  # Array defination
  # [key, name, alert_mesage, timeout, server, imap_port, smtp_port]
  MAILBOX_SERVER_PROFILES = [
    [:gmail,      'mailbox.gmail',    I18n.t('mailbox.smtp_alert_gmail'),    10, "imap.gmail.com", 993, "smtp.gmail.com", 587],
    [:outlook,    'mailbox.outlook',  '',                                    10, "outlook.office365.com", 993, "smtp.office365.com", 587],
    [:other,      'mailbox.other',    I18n.t('mailbox.smtp_alert_other'),    4],
    [:ms_graph,      '',         '',                                         10, MS_GRAPH_URL, 443, MS_GRAPH_URL, 443]
  ]
   
  # [*@freshworks.com]
  DISALLOWED_EMAIL_REGEXES = [/\A[a-zA-Z0-9._%+-]+@freshworks\.com\z/]

  SERVER_PROFILES = MAILBOX_SERVER_PROFILES.map { |a| [a[4], a[5], a[6], a[7]] }
  AUTHENTICATION_OPTIONS = AUTHENTICATION_TYPES.map { |a| [a[1], a[0]] }

  TIMEOUT_OPTIONS = Hash[MAILBOX_SERVER_PROFILES.collect { |i| [i[0], i[3]] }]

  # mailbox_id is a product specific email config id
  MANDATORY_IMAP_FIELDS = %i(pod_info folder status mailbox_id user_name to_email protocol_type internal_code).freeze
  MANDATORY_SMTP_FIELDS = %i(reply_email status mailbox_id protocol_type internal_code).freeze
  STATUS = %w(running suspended failed suspension_warning).freeze
  TYPE = [IMAP, SMTP, MS_GRAPH_API].freeze
  SUSPENDED = 1
  RUNNING = 0
  UNKNOWN_ERROR_TYPE = 2
  SUSPENSION_WARNING = 3
  EXCLUDE_NOTIFICATION_TYPES = [0, 1, 3].freeze
  KNOWN_ERROR_MAP = {
    # IMAP error codes start from here
    541 => 'invalid_login',
    542 => 'server_response_invalid',
    543 => 'email_bad_request',
    544 => 'mailbox_idle',
    545 => 'folder_unavailable',
    546 => 'unable_to_connect',
    547 => 'unable_fetch_status',
    548 => 'io_error',
    561 => 'ssl_errror',
    562 => 'tcp_connection',
    563 => 'tcp_refused',
    564 => 'server_no_resp',
    565 => 'bye_response',
    566 => 'tcp_socket',
    569 => 'io_error',
    # SMTP error codes start from here
    420 => 'timeout_error',
    421 => 'temporary_problems',
    454 => 'connection_limit_reached',
    500 => 'server_error',
    535 => 'auth_error',
    555 => 'syntax_error'
  }
  UNKNOWN_ERROR_MAP = {
    1 => 'mailbox_suspended',
    2 => 'unknown_error'
  }
  SMTP_FAILURE_THRESHOLD = 25
  ERROR_MAP = KNOWN_ERROR_MAP.merge(UNKNOWN_ERROR_MAP)

  REFRESH_TOKEN = 'refresh_token'.freeze
  GRAPH_USER_READ_SCOPE = 'https://graph.microsoft.com/User.Read'.freeze
  GRAPH_ME_ENDPOINT = 'https://graph.microsoft.com/v1.0/me'.freeze
  SEND_AS_DENIED_ERROR = '554 5.2.252 SendAsDenied'.freeze
  CONN_LIMIT_EXCEEDED_ERROR = 'Concurrent connections limit exceeded'.freeze
  EMAIL_TICKET_CREATION_FAILURE_NOTIF_DOMAIN = "email_ticket_creation_failure_alert.#{AppConfig['base_domain'][Rails.env]}".freeze

  IMAP_INTERNAL_ERROR_CODES = {
    'FW.CUST.IN.5.000' => 5000, # this is the generic internal code when email platform don't have a exact match
    'FW.CUST.IN.5.001' => 5001,
    'FW.CUST.IN.5.002' => 5002,
    'FW.CUST.IN.5.003' => 5003,
    'FW.CUST.IN.5.004' => 5004,
    'FW.CUST.IN.5.005' => 5005,
    'FW.CUST.IN.5.006' => 5006,
    'FW.CUST.IN.5.007' => 5007,
    'FW.CUST.IN.5.008' => 5008,
    'FW.CUST.IN.5.009' => 5009,
    'FW.CUST.IN.5.010' => 5010
  }

  IMAP_INTERNAL_ERROR_CODES_MAPPING = {
    5000 => 'imap_unexpected_error_occurred',
    5001 => 'imap_authentication_failure',               # Invalid credentials, Too many simultaneous connections (Failure)
    5002 => 'mailbox_blocked_or_unavailable',            # Account has been deleted, Account is temporarily unavailable.
    5003 => 'imap_multi_factor_authentication_required', # Application-specific password required, NO Login fail
    5004 => 'imap_server_connection_failure',            # Unable to create TCP connection to email server, BAD User is authenticated but not connected.
    5005 => 'issue_with_server',                         # NO Server Unavailable, Bad Request
    5006 => 'imap_mailbox_access_restricted',            # Due to a configuration change made by your administrator, or because you moved to a new location, you must use multi-factor authentication to access
    5007 => 'token_expired_or_revoked',                  # Token has been expired or revoked, The provided grant has expired due to it being revoked, a fresh auth token is needed
    5008 => 'mailbox_or_folder_not_exist',               # NO Mailbox does not exist, Specified Folder (INBOX) not exist .
    5009 => 'connection_limit_exceeded',                 # NO [UNAVAILABLE] Maximum number of connections from user+IP exceeded
    5010 => 'ssl_exception'                              # Unable to communicate with IMAP Server due to SSLException
  }

  SMTP_INTERNAL_ERROR_CODES = {
    'FW.CUST.OUT.5.000' => 5000, # this is the generic internal code when email platform don't have a exact match
    'FW.CUST.OUT.5.001' => 5001,
    'FW.CUST.OUT.5.002' => 5002,
    'FW.CUST.OUT.4.005' => 4005,
    'FW.CUST.OUT.5.005' => 5005,
    'FW.CUST.OUT.5.006' => 5006,
    'FW.CUST.OUT.5.007' => 5007,
    'FW.CUST.OUT.5.011' => 5011,
    'FW.CUST.OUT.5.012' => 5012
  }

  SMTP_INTERNAL_ERROR_CODES_MAPPING = {
    5000 => 'smtp_unexpected_error_occurred',
    5001 => 'smtp_authentication_failure',                    # Error: authentication failed: authentication failure OR Username and Password not accepted
    5002 => 'mailbox_limit_exceeded',                         # Daily user sending quota exceeded or Message submission rate for client has exceeded the configured limit
    4005 => 'temporary_authentication_failure',               # Temporary System Problem
    5005 => 'temporary_authentication_failure',               # Temporary System Problem OR Cannot authenticate due to temporary system problem. Try again later
    5006 => 'smtp_server_connection_failure',                 # Could not convert socket to TLS, Couldn't connect to host, port, timeout, Service not active
    5007 => 'authentication_unsuccessful_or_token_expired',   # The refresh token has expired due to inactivity OR Authentication unsuccessful, SmtpClientAuthentication is disabled for the Tenant
    5011 => 'smtp_multi_factor_authentication_required',      # Application-specific password required.
    5012 => 'smtp_mailbox_access_restricted'                 # SendAsDenied; mailbox A not allowed to send as mailbox B OR Mail server temporarily rejected message, Mailbox cannot be accessed
  }

  # Internal code string (e.g. FW.CUST.GRAPH.5.001) => error_type id for Graph incoming
  MS_GRAPH_IN_CODE_IDS = {
    'FW.CUST.GRAPH.5.001' => 5001
  }

  # Internal code string => error_type id for Graph outgoing
  MS_GRAPH_OUT_CODE_IDS = {
    'FW.CUST.GRAPH.5.001' => 5001
  }

  # Maps error_type (int) to I18n key for MS Graph incoming mailbox errors
  MS_GRAPH_IN_CODE_MAPPING = {
    5001 => 'ms_graph_incoming_authentication_failure',
  }

  EMAIL_DEDUPE_STATUS = {
    in_progress: 1,
    processed: 2
  }.freeze

  EMAIL_DEDUPE_INPROGRESS_MAX_TIME = 30.minutes.to_i

  # Maps error_type (int) to I18n key for MS Graph outgoing mailbox errors
  MS_GRAPH_OUT_CODE_MAPPING = {
    5001 => 'ms_graph_outgoing_authentication_failure'
  }

  ALL_INTERNAL_ERROR_TYPE_NAMES = (
    IMAP_INTERNAL_ERROR_CODES_MAPPING.values +
    SMTP_INTERNAL_ERROR_CODES_MAPPING.values +
    MS_GRAPH_IN_CODE_MAPPING.values +
    MS_GRAPH_OUT_CODE_MAPPING.values
  ).freeze
end
