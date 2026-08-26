# frozen_string_literal: true
module Itil::CredentialsConstants
  TYPES = {
    1 => 'API Key',
    2 => 'Basic Auth',
    3 => 'No Auth',
    4 => 'OAuth 2.0',
    5 => 'Personal Access Token'
  }
  INVERT_TYPES = TYPES.invert
  AUTH_MAPPING = {
    1 => 'api_value',
    2 => 'password',
    5 => 'personal_access_token'
  }
  AUTH_KEY_MAPPING = {
    1 => 'api_key',
    2 => 'username'
  }
  ATTRIBUTES = [:name, :credential_type, :active, :grant_type, :req_type, oauth_token:{}, credential_data:{}]
  FILTER_LIST_ATTRIBUITES = [:credential_type, :app_name, :search_key].freeze
  GRANT_TYPE = {
    1 => 'auth_code',
    2 => 'client_credential'
  }
  INVERTED_GRANT = GRANT_TYPE.invert
  REQUEST_TYPE = {
    1 => 'request_header',
    2 => 'request_body'
  }
  INVERTED_REQUEST_TYPE = REQUEST_TYPE.invert
  INLINE_CREDENTIAL = '-1'
  REQUESTED_FOR_INLINE_AUTH = [INVERT_TYPES['API Key'].to_s, INVERT_TYPES['Basic Auth'].to_s]
  APP_LIST = %w(dropbox_-_saas_management pagerduty_-_orch zoom_-_orch jira_-_orch adobe_sign_-_orch)
  DEVOPS_APP_NAME = [DevopsPlatform::Public::Constants::GITHUB_DEVOPS, DevopsPlatform::Public::Constants::AZURE_DEVOPS, DevopsPlatform::Public::Constants::JIRA_DEVOPS]
  OFFICE_365_URL = 'accounts.accesscontrol.windows.net'
  ONDEMAND_URL = 'hana.ondemand.com'
  APP_NAME_BLANK = '...'
  CITRIX_URL = 'api.cloud.com/cctrustoauth2'
  DEFAULT_EXCLUDE_KEYS = [:extract_access_token, :logger]
  ON_FAILURE_RETRY_EXCLUDE_KEYS = [:token_url, :redirect_uri, :authorize_url, :connection_opts]
  EXCLUDE_KEYS_BY_PROVIDER = {
    CITRIX_URL => [:token_url, :redirect_uri, :authorize_url, :connection_opts]
  }
  DEFAULT_TOKEN_EXPIRY_SECONDS = 3600
end
