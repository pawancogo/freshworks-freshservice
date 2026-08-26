AppConfig = YAML.load_file(File.join(Rails.root, 'config', 'config.yml')).with_indifferent_access

NodeConfig = YAML.load_file(File.join(Rails.root, 'config', 'node_js.yml'))[Rails.env]

AddonConfig = YAML.load_file(File.join(Rails.root, 'config', 'addons.yml'))

ChromeExtensionConfig = YAML.load_file(File.join(Rails.root, 'config', 'chrome_extension.yml'))[Rails.env]

MobileConfig = YAML.load_file(File.join(Rails.root, 'config', 'mobile_config.yml'))

AdminApiConfig = YAML.load_file(File.join(Rails.root,'config','fdadmin_api_config.yml'))

PodConfig = YAML.load_file(File.join(Rails.root, 'config', 'pod_info.yml'))

EnrichmentConfig = YAML::load_file(File.join(Rails.root, 'config', 'enrichment', 'config.yml'))

FreshpipeServiceConfig = YAML::load_file(File.join(Rails.root, 'config', 'fresh_pipe_config.yml'))[Rails.env]

MlServiceConfig = YAML::load_file(File.join(Rails.root, 'config', 'ml_api.yml'))[Rails.env]

VAOnPortalConfig = YAML::load_file(Rails.root.join('config/va_on_portal.yml'))[Rails.env]

CreSandboxConfig = YAML::load_file(File.join(Rails.root, 'config', 'sandbox_cre.yml'))[Rails.env]

IrisNotificationsConfig = YAML::load_file(File.join(Rails.root, 'config', 'iris_notifications.yml'))[Rails.env]

FreshopsSubdomains =  AppConfig['freshops_subdomain'].map { |k,v| v }.flatten
NonLiveSubdomains = AppConfig['non_live_supreme_endpoint'].map { |_k, v| v }.flatten

TaskSchedulerConfig = YAML.load_file(File.join(Rails.root, 'config', 'task_scheduler.yml'))[Rails.env]

PartnerSubdomains =  AppConfig['partner_subdomain'].map { |k,v| v }.flatten

BLUE_INTERNAL_ACCOUNTS = AppConfig["blue_internal_accounts"]

SandboxConfig = YAML::load_file("#{Rails.root}/config/sandbox/config.yml")
API_CONFIG_TOOLS= YAML::load_file(File.join(Rails.root, 'config', 'api_config_internal_tools.yml'))[Rails.env].symbolize_keys!

OmnibarConfig = YAML::load_file(File.join(Rails.root, 'config', 'omnibar.yml'))[Rails.env]

ConvUiConfig = YAML::load_file(File.join(Rails.root, 'config', 'conversational_ui.yml'))[Rails.env]

FreshcallerConfig = YAML::load_file(File.join(Rails.root, 'config', 'freshcaller.yml'))[Rails.env]

FreshchatConfig = Psych.load_file("#{Rails.root}/config/freshchat.yml")[Rails.env]

CentralWebhookConfig = Psych.load_file("#{Rails.root}/config/webhook_central.yml")[Rails.env]

FORMSERV_CONFIG = YAML::load_file(File.join(Rails.root, 'config', 'formserv.yml'))[Rails.env]

FROALA_CONFIG = YAML.load_file(Rails.root.join("config/froala.yml"))[Rails.env].with_indifferent_access

CONVERSATION_STORE_CONFIG = YAML::load_file(Rails.root.join('config/conv_store_config.yml'))[Rails.env].with_indifferent_access

LEGO_CONFIG = Psych.load_file("#{Rails.root}/config/lego.yml")[Rails.env]

LEGO_ARCHIVAL_CONFIG = YAML.load_file(Rails.root.join("config/lego_archival.yml"))[Rails.env]

# FORMSERV_BOT_CONFIG = YAML::load_file(File.join(Rails.root, 'config', 'formserv_bot.yml'))[Rails.env]

API_V2_PATH = ((Rails.env.development? && ENV['DEV_CONTAINER'].blank?) ? "http://localhost.freshservice-dev.com:4000/api/_" : "/api/_").freeze

ES_V2_CONFIG = YAML::load_file(File.join(Rails.root, 'config/esv2_config.yml'))[Rails.env].symbolize_keys

ER_JOURNEY_CONFIG = YAML::load_file(Rails.root.join('config/journeys.yml').to_s).symbolize_keys

JOURNEY_API_CONFIG = YAML::load_file(Rails.root.join('config/journey_api_config.yml').to_s).deep_symbolize_keys

ADMIN_ROLES_LIST = YAML::load_file(File.join("#{Rails.root}/config/admin_roles.yml")).symbolize_keys

CollabConfig = YAML.load_file(File.join(Rails.root, 'config', 'collab.yml'))[Rails.env]

KairosConfig = YAML.load_file(File.join(Rails.root, 'config', 'kairos.yml'))[Rails.env]

FRESHVISUALS_CONFIG = YAML.load_file(File.join(Rails.root, 'config', 'freshvisuals.yml'))[Rails.env]

INLINE_MANUAL_TOKENS = YAML::load_file(File.join(Rails.root, 'config', 'inline_manual.yml'))["inline_manual"][Rails.env]

APPCUES_TOKENS = YAML.load_file(Rails.root.join('config/appcues.yml'))["appcues"][Rails.env]

EMAIL_SERVICE_CONFIG = YAML.load_file("#{Rails.root}/config/email_service.yml")[Rails.env].deep_symbolize_keys!

report_yaml = YAML.load_file("#{Rails.root}/config/report_privileges.yml")

REPORT_PRIVILEGES = report_yaml[:privileges]

BUSINESS_AGENT_ALLOWED_REPORT_PRIVILEGES = report_yaml[:business_agent]

BUSINESS_WORKSPACE_ALLOWED_REPORT_PRIVILEGES = report_yaml[:business_workspace]

BUSINESS_WORKSPACE_ALLOWED_REPORT_PRIVILEGES_IT = report_yaml[:business_workspace_it_privilege]

RESTRICTED_REPORT_PRIVILEGES_FOR_IT_WORKSPACE = report_yaml[:restricted_reports_for_it_workspace]

HAYSTACK_CONFIG = Psych::load_file(File.join(Rails.root, 'config', 'haystack_config.yml'))[Rails.env]

RTS_CONFIG = YAML::load_file(File.join(Rails.root, 'config', 'rts_config.yml'))[Rails.env].symbolize_keys

FRESHCHANNEL_CONFIG = YAML::load_file(File.join(Rails.root, 'config', 'freshchannel.yml'))[Rails.env].symbolize_keys


ORCHESTRATOR_CONFIG = YAML::load_file(File.join(Rails.root, 'config', 'orchestrator.yml'))[Rails.env].deep_symbolize_keys!

FRESHRELEASE_CONFIG = YAML.load_file(File.join(Rails.root, 'config', 'freshrelease.yml'))[Rails.env].symbolize_keys

OMNI_PROXY_CONFIG = YAML.load_file(File.join(Rails.root, 'config', 'omni_proxy.yml'))[Rails.env].symbolize_keys

TRACING_CONFIG = YAML.load_file(Rails.root.join('config', 'tracing.yml'))[Rails.env].symbolize_keys

SERVICE_BOT_CONFIG = YAML::load_file(File.join(Rails.root, 'config', 'service_bot.yml')).with_indifferent_access

VIRTUAL_AGENT_CONFIG_MATRIX = YAML::load_file("#{Rails.root}/config/virtual_agent_config_matrix.yml").with_indifferent_access

ANALYTICS_CONFIG = YAML.load_file(File.join(Rails.root, 'config', 'analytics_config.yml'))[Rails.env]

FRESH_ID_V2_CONFIG = YAML.load_file(Rails.root.join('config', 'freshid_v2.yml'))[Rails.env].symbolize_keys

EXPLORE_PLAN_CONFIG = YAML.load_file("#{Rails.root}/config/explore_plan.yml").with_indifferent_access

BILLING_CONFIG = YAML.load_file(File.join(Rails.root, 'config', 'billing_config.yml'))[Rails.env].symbolize_keys

HAYSTACK_UFL_DEBUG_LOGS_CONFIG = YAML.load_file(Rails.root.join('config/haystack_ufl_debug_logs_config.yml'))[Rails.env]

SIDEKIQ_UI_CONFIG = YAML.load_file(Rails.root.join("config/sidekiq_ui.yml"))

CITADEL_CONFIG = YAML.load_file(Rails.root.join('config/citadel.yml'))[Rails.env].symbolize_keys

SIDEKIQ_CLIENT_CONFIG = YAML::load_file(Rails.root.join('config/sidekiq_client.yml'))[Rails.env].with_indifferent_access

SENTRY_CONFIG = YAML.load_file(Rails.root.join('config/sentry.yml'))[Rails.env].symbolize_keys

API_OAUTH_SCOPES = YAML.load_file(Rails.root.join('config/api_oauth_scopes.yml'))['scopes']

INTERSTELLAR_CONFIG = YAML::load_file(File.join(Rails.root, 'config', 'interstellar.yml'))[Rails.env]

SHAREPOINT_CONFIG = YAML.load_file(Rails.root.join('config/sharepoint.yml'))[Rails.env].with_indifferent_access

REGION_COUNTRY_MAPPING_CONFIG = YAML::load_file(Rails.root.join('config/region_country_mapping.yml'))[Rails.env].with_indifferent_access

APPROVALS_SERVICE_CONFIG = YAML::load_file(Rails.root.join('config/approvals_service.yml'))[Rails.env].deep_symbolize_keys!

TASK_SERVICE_CONFIG = YAML::load_file(Rails.root.join('config/task_service.yml'))[Rails.env].deep_symbolize_keys!

KARAFKA_CONSUMER_CONFIG = YAML::load_file(Rails.root.join('config/karafka/karafka.yml'))[Rails.env]['karafka'].deep_symbolize_keys!

SANDBOX_SDK_CONFIG = YAML::load_file(Rails.root.join('config/sandbox_sdk_config.yml'))[Rails.env]['sandbox_sdk'].deep_symbolize_keys!

AURORA_SEARCH_CONFIG = YAML::load_file(Rails.root.join('config/aurora_search.yml').to_s)[Rails.env].deep_symbolize_keys!

PARTNER_MIGRATION_CONFIG = YAML::load_file(Rails.root.join('config/partner_migration_config.yml'))[Rails.env].deep_symbolize_keys!

BULK_IMPORT_CONFIG = YAML::load_file(Rails.root.join('config/bulk_import.yml'))[Rails.env].deep_symbolize_keys!

CSP_URLS = YAML.load_file(Rails.root.join('config/csp.yml'))[Rails.env]


# FreshidGoogleAuthConfig = YAML.load_file(Rails.root.join('config', 'freshid_google_auth.yml'))

if ENV['DEV_CONTAINER']
  FORMSERV_CONFIG.merge!(
    'api_token' => ENV.fetch('FORMSERV_API_KEY', 'dummy'),
    'connection_timeout' => ENV.fetch('FORMSERV_CONNECTION_TIMEOUT', 25).to_i,
    'open_connection_timeout' => ENV.fetch('FORMSERV_OPEN_CONNECTION_TIMEOUT', 25).to_i
  ) # read formserv config from podman container env.
  ES_V2_CONFIG[:esv2_service_host] = 'search-service:8080' # container to container communication
end
