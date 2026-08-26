# frozen_string_literal: true
module Software
  module SaasDiscoveryConstants
    INDEX_API_FILTER_FIELDS = %w( integration status ).freeze
    SYNC_NOW_FIELDS = %w( integration config_id ).freeze
    STATUS_MAPPING = {
      success: 'SUCCESS',
      failed: 'FAILED',
      in_progress: 'IN_PROGRESS',
      incomplete: 'INCOMPLETE',
      not_started: 'NOT_STARTED',
      not_available: 'NOT_AVAILABLE'
    }.deep_freeze
    STATUS_PARAMS = (STATUS_MAPPING.map { |_key, value| value } - [STATUS_MAPPING[:not_started], STATUS_MAPPING[:not_available]]).freeze
    SAAS_APP_CONFIG = [
      [ 'okta', 'Okta', '/images/saas_management/okta_logo.svg' ],
      [ 'onelogin', 'Onelogin', '/images/saas_management/onelogin_logo.svg' ],
      [ 'box', 'Box', '/images/saas_management/box_logo.svg' ],
      [ 'zoom', 'Zoom', '/images/saas_management/zoom_logo.svg' ],
      [ 'gsuite', 'Gsuite', '/images/saas_management/gsuite_logo.svg' ],
      [ 'azuread', 'Azure AD', '/images/saas_management/azure_ad_logo.svg' ],
      [ 'azure_ad', 'Azure AD', '/images/saas_management/azure_ad_logo.svg' ],
      [ 'docusign', 'DocuSign', '/images/saas_management/docusign_logo.svg' ],
      [ 'dropbox_business', 'Dropbox', '/images/saas_management/dropbox_logo.svg' ],
      [ 'dropbox', 'Dropbox', '/images/saas_management/dropbox_logo.svg' ],
      [ 'slack', 'Slack', '/images/saas_management/slack_logo.svg' ],
      [ 'smartsheet', 'Smartsheet', '/images/saas_management/smartsheet_logo.svg' ],
      [ 'microsoft 365', 'Microsoft 365', '/images/saas_management/office365_logo.svg' ],
      [ 'microsoft_365', 'Microsoft 365', '/images/saas_management/office365_logo.svg' ],
      [ 'salesforce', 'Salesforce', '/images/saas_management/salesforce_logo.svg'],
      [ 'jira', 'Jira', '/images/saas_management/jira_logo.svg']
    ].deep_freeze
    FO_APP_IDS = SAAS_APP_CONFIG.map(&:first).deep_freeze
    FO_APP_ID_VS_APP_NAME = Hash[SAAS_APP_CONFIG.map { |e| [e[0], e[1]] }].deep_freeze
    SAAS_APP_LOGO_URLS = Hash[SAAS_APP_CONFIG.map { |e| [e[0], e[2]] }].deep_freeze
    CONFIG_STEPS = [ :credential_verification, :app_sync_status, :app_user_sync_status, :app_user_usage_sync_status ].freeze
  end
end
